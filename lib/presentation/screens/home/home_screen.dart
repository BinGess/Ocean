import 'package:mindflow/l10n/journal_copy.dart';
import 'package:mindflow/core/audio/voice_wav.dart';
import 'dart:async';
import 'lake_backdrop.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../../../domain/entities/record.dart';
import '../../../domain/entities/quote.dart';
import '../../bloc/audio/audio_bloc.dart';
import '../../bloc/audio/audio_state.dart';
import '../../bloc/audio/audio_event.dart';
import '../../bloc/record/record_bloc.dart';
import '../../bloc/record/record_state.dart';
import '../../bloc/record/record_event.dart';
import '../../widgets/processing_choice_modal.dart';
import '../../widgets/mood_selection_modal.dart';
import '../../widgets/nvc_confirmation_modal.dart';
import '../../widgets/nvc_error_dialog.dart';
import '../../widgets/nvc_analyzing_modal.dart';
import '../../widgets/ai_auth_dialog.dart';
import '../settings/settings_screen.dart';
import '../records/mood_calendar_screen.dart';
import 'emotion_input_screen.dart';
import '../../../core/di/injection.dart';
import '../../../core/services/ai_auth_service.dart';
import '../../../core/services/quote_preloader.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_typography.dart';
import '../../../l10n/app_localizations.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  String? _completedAudioPath;
  // 用户编辑后的转写文本 - 用于NVC分析确认页面回显
  String? _editedTranscription;
  DateTime? _selectedRecordDateTime;
  List<Quote> _quotes = [];
  bool _quotesLoaded = false;
  int _currentQuoteIndex = 0;
  int _requestedQuoteIndex = 0;
  late final AnimationController _quoteOpacity;
  Timer? _quoteAutoSwitchTimer;
  // 防止错误弹窗重复显示
  bool _isShowingErrorDialog = false;
  // 防止NVC确认弹窗重复显示（分析完成后BLoC可能多次触发）
  bool _isShowingNVCConfirmation = false;
  // 记录上次处理的错误消息，避免重复处理同一个错误
  String? _lastHandledError;
  String? _lastHandledTranscriptionError;

  AppLocalizations get _l10n => AppLocalizations.of(context)!;

  List<String> get _fallbackQuoteTexts {
    if (Localizations.localeOf(context).languageCode == 'en') {
      return const [
        'Observe the moment without judgment',
        'Write slowly. Your heart will catch up',
        'Let this page hold the present',
      ];
    }
    return [
      JournalCopy.of(context).text("观察当下，不做评判"),
      JournalCopy.of(context).text("慢慢写，心会跟上来"),
      JournalCopy.of(context).text("把此刻交给这一页"),
    ];
  }

  @override
  void initState() {
    super.initState();
    _quoteOpacity = AnimationController(
      vsync: this,
      value: 1,
      duration: const Duration(milliseconds: 150),
      reverseDuration: const Duration(milliseconds: 90),
    )..addStatusListener(_onQuoteFade);
    // 注：不在此处加载记录列表，避免与 RecordsScreen 冲突
    // RecordsScreen 会加载完整的记录列表
    // 如果在此处使用 limit:5 加载，会覆盖 RecordsScreen 的完整列表

    // 注：权限和预热已在 AppEntryPoint 开屏期间处理
    // 这里仅作为备用检查，确保权限状态正确
    _checkAndRequestPermission();

    _loadQuotes();
  }

  /// 加载文案数据（使用QuotePreloader支持离线）
  Future<void> _loadQuotes() async {
    try {
      final preloader = getIt<QuotePreloader>();
      await preloader.preload();
      if (!mounted) return;
      setState(() {
        _quotes = preloader.getCachedQuotes();
        _currentQuoteIndex = 0;
        _quotesLoaded = true;
      });
      _startQuoteAutoSwitch();
      debugPrint('Successfully loaded ${_quotes.length} quotes from preloader');
    } catch (e) {
      debugPrint('Error loading quotes: $e');
      if (!mounted) return;
      setState(() => _quotesLoaded = true);
      _quoteAutoSwitchTimer?.cancel();
    }
  }

  void _startQuoteAutoSwitch() {
    _quoteAutoSwitchTimer?.cancel();
    if (_quotes.length <= 1) return;
    _quoteAutoSwitchTimer = Timer.periodic(const Duration(seconds: 7), (_) {
      if (mounted &&
          !MediaQuery.disableAnimationsOf(context) &&
          !MediaQuery.accessibleNavigationOf(context) &&
          (ModalRoute.isCurrentOf(context) ?? true) &&
          TickerMode.valuesOf(context).enabled) {
        _switchToNextQuote();
      }
    });
  }

  void _switchToNextQuote() {
    if (!mounted || _quotes.length < 2) return;
    _requestedQuoteIndex = (_requestedQuoteIndex + 1) % _quotes.length;
    if (AppMotion.reduced(context)) {
      setState(() => _currentQuoteIndex = _requestedQuoteIndex);
      _quoteOpacity.value = 1;
    } else if (_requestedQuoteIndex == _currentQuoteIndex) {
      _quoteOpacity.forward();
    } else if (_quoteOpacity.status != AnimationStatus.reverse) {
      _quoteOpacity.reverse();
    }
  }

  void _onQuoteFade(AnimationStatus status) {
    if (status != AnimationStatus.dismissed) return;
    // Swap the only text node at zero opacity. Repeated taps update the
    // destination without mounting any outgoing paragraphs.
    setState(() => _currentQuoteIndex = _requestedQuoteIndex);
    _quoteOpacity.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context) && _quoteOpacity.isAnimating) {
      _currentQuoteIndex = _requestedQuoteIndex;
      _quoteOpacity.value = 1;
    }
  }

  String get _quoteText {
    if (_quotes.isEmpty) return _fallbackQuoteTexts.first;
    return _quotes[_currentQuoteIndex]
        .localizedContent(Localizations.localeOf(context).languageCode)
        .trim();
  }

  /// 备用权限检查（已禁用，避免重复弹窗）
  /// 权限已在 AppEntryPoint 开屏期间请求
  /// 这里不再主动检查，避免触发重复的权限对话框
  void _checkAndRequestPermission() {
    // 不再调用 AudioCheckPermission，因为 record 包的 hasPermission()
    // 在首次调用时会触发系统权限弹窗
    // 权限请求已在 AppEntryPoint 中统一处理
  }

  Future<void> _handleRecordComplete(String audioPath) async {
    setState(() {
      _completedAudioPath = audioPath;
      _editedTranscription = null; // 清除上次编辑的转写文本
      // 捕获录音结束时刻：后续 Modal 用此作为记录时间，
      // 避免等待转写/AI 分析期间 DateTime.now() 偏晚
      _selectedRecordDateTime = DateTime.now();
    });
    // 清除上次错误记录，允许新的错误被处理
    _lastHandledError = null;
    _lastHandledTranscriptionError = null;

    // 获取AudioState以检查是否有流式转写结果
    final audioState = context.read<AudioBloc>().state;
    final streamTranscription = audioState.realtimeTranscription?.trim() ?? '';
    final tooShort =
        streamTranscription.isEmpty && !await VoiceWav.canTranscribe(audioPath);
    if (!mounted || _completedAudioPath != audioPath) return;
    if (tooShort) {
      _completedAudioPath = null;
      HapticFeedback.lightImpact();
      showJournalSnackBar(
        context,
        _l10n.homeContentTooShortRetry,
        icon: Icons.info_outline,
        iconColor: AppColors.warning,
      );
      return;
    }

    // 如果有流式转写结果，直接使用；否则触发传统转写
    if (streamTranscription.isNotEmpty) {
      // 使用流式转写结果，直接显示处理选择模态框

      _showProcessingChoice(streamTranscription);
    } else {
      // 没有流式转写结果，触发传统转写
      debugPrint('HomeScreen: 触发传统转写');
      context.read<RecordBloc>().add(RecordTranscribe(audioPath));

      // 保存录音结束时刻快照，避免 builder 闭包捕获 _selectedRecordDateTime 被后续清除
      final recordingEndTime = _selectedRecordDateTime;

      // 显示处理选择模态框（等待转写完成）
      showModalBottomSheet<ProcessingResult>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        isDismissible: false,
        builder: (context) {
          return BlocBuilder<RecordBloc, RecordState>(
            builder: (context, state) {
              return ProcessingChoiceModal(
                transcription: state.transcription ?? '',
                transcriptionErrorMessage: state.needsTranscriptionAuth
                    ? _l10n.processingManualInputRequired
                    : state.transcriptionErrorMessage,
                initialDateTime: recordingEndTime,
                onSelect: (result) => Navigator.of(context).pop(result),
                onCancel: () => Navigator.of(context).pop(),
              );
            },
          );
        },
      ).then((result) {
        if (result != null && _completedAudioPath != null) {
          _handleProcessingModeSelected(result.mode,
              editedTranscription: result.transcription,
              selectedDateTime: result.selectedDateTime);
        } else if (mounted) {
          _clearCompletedAudio();
        }
      });
    }
  }

  /// 显示处理选择模态框
  void _showProcessingChoice(String transcription) {
    // 保存录音结束时刻快照，避免 builder 闭包捕获 _selectedRecordDateTime 被后续清除
    final recordingEndTime = _selectedRecordDateTime;
    showModalBottomSheet<ProcessingResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: false,
      builder: (context) {
        return ProcessingChoiceModal(
          transcription: transcription,
          initialDateTime: recordingEndTime,
          onSelect: (result) => Navigator.of(context).pop(result),
          onCancel: () => Navigator.of(context).pop(),
        );
      },
    ).then((result) {
      if (result != null && _completedAudioPath != null) {
        _handleProcessingModeSelected(result.mode,
            editedTranscription: result.transcription,
            selectedDateTime: result.selectedDateTime);
      }
    });
  }

  /// 处理AI授权请求
  Future<void> _handleAIAuthRequest(
    BuildContext context,
    RecordState state,
  ) async {
    final result = await AIAuthDialog.show(context: context);

    if (result == true) {
      // 用户同意授权
      await getIt<AIAuthService>().grant();

      // 重新触发AI分析
      if (state.transcription != null && state.transcription!.isNotEmpty) {
        if (!context.mounted) return;
        context.read<RecordBloc>().add(
              RecordAnalyzeNVC(state.transcription!),
            );
      }
    } else {
      // 用户拒绝授权
      if (!context.mounted) return;
      _showAuthDeniedGuidance(context);
    }
  }

  /// 显示拒绝授权引导
  void _showAuthDeniedGuidance(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.info_outline, color: AppColors.warning),
            const SizedBox(width: 8),
            Expanded(
              child: Text(_l10n.aiNeedsAuthSnackbar),
            ),
          ],
        ),
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: _l10n.goToSettings,
          textColor: AppColors.accent,
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            );
          },
        ),
      ),
    );
  }

  void _handleProcessingModeSelected(
    ProcessingMode mode, {
    String? editedTranscription,
    DateTime? selectedDateTime,
  }) async {
    // 优先使用用户编辑后的转写文本，其次流式转写，最后RecordBloc的转写
    final audioPath = _completedAudioPath;
    final audioState = context.read<AudioBloc>().state;
    final streamTranscription = audioState.realtimeTranscription;
    final recordTranscription = context.read<RecordBloc>().state.transcription;
    final transcription = (editedTranscription ??
            (streamTranscription?.trim().isNotEmpty == true
                ? streamTranscription
                : recordTranscription))
        ?.trim();
    final effectiveSelectedDateTime =
        selectedDateTime ?? _selectedRecordDateTime ?? DateTime.now();

    if (audioPath == null && (transcription == null || transcription.isEmpty)) {
      return;
    }

    // 保存编辑后的转写文本，用于NVC分析确认页面回显
    _editedTranscription = transcription;
    _selectedRecordDateTime = effectiveSelectedDateTime;

    switch (mode) {
      case ProcessingMode.onlyRecord:
        context.read<RecordBloc>().add(
              RecordCreateQuickNote(
                audioPath: audioPath,
                mode: mode,
                transcription: transcription,
                createdAt: effectiveSelectedDateTime,
              ),
            );
        break;

      case ProcessingMode.withMood:
        final moods = await MoodSelectionModal.show(context: context);
        if (moods != null) {
          if (!mounted) return;
          context.read<RecordBloc>().add(
                RecordCreateQuickNote(
                  audioPath: audioPath,
                  mode: mode,
                  transcription: transcription,
                  selectedMoods: moods,
                  createdAt: effectiveSelectedDateTime,
                ),
              );
        }
        break;

      case ProcessingMode.withNVC:
        // 检查转写内容是否有效
        if (transcription == null ||
            transcription.isEmpty ||
            transcription == '正在转写中...') {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.hourglass_empty,
                      color: AppColors.warning, size: 20),
                  const SizedBox(width: 8),
                  Text(_l10n.homeTranscriptionPending),
                ],
              ),
              duration: const Duration(seconds: 2),
            ),
          );
          return;
        }

        // 触发 NVC 分析，分析完成后会在 BlocListener 中处理
        if (transcription.isNotEmpty) {
          // 首先检查 AI 授权
          final aiAuthService = getIt<AIAuthService>();
          final isAuthorized = await aiAuthService.isAuthorized;

          if (!isAuthorized) {
            // 显示 AI 授权对话框
            if (!mounted) return;
            final authResult = await AIAuthDialog.show(context: context);

            if (authResult == true) {
              // 用户同意授权
              await aiAuthService.grant();
            } else {
              // 用户拒绝授权，显示引导提示
              if (!mounted) return;
              _showAuthDeniedGuidance(context);
              return;
            }
          }

          // 授权通过，显示NVC分析加载动画弹窗
          if (!mounted) return;
          NVCAnalyzingModal.show(
            context: context,
            transcription: transcription,
          );
          context.read<RecordBloc>().add(RecordAnalyzeNVC(transcription));
          // 注意：这里不要立即清除 _completedAudioPath，因为后续保存还需要它
        } else {
          // 如果没有转写文本，无法分析，降级为直接保存
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.info_outline,
                      color: AppColors.warning, size: 20),
                  const SizedBox(width: 8),
                  Flexible(child: Text(_l10n.homeNoTranscriptionFallback)),
                ],
              ),
              duration: const Duration(seconds: 3),
            ),
          );
          context.read<RecordBloc>().add(
                RecordCreateQuickNote(
                  audioPath: audioPath,
                  mode: ProcessingMode.onlyRecord,
                  transcription: transcription,
                  createdAt: effectiveSelectedDateTime,
                ),
              );
          // _clearCompletedAudio(); // 移至 BlocListener 处理
        }
        break;
    }
  }

  void _clearCompletedAudio() {
    setState(() {
      _completedAudioPath = null;
      _editedTranscription = null;
      _selectedRecordDateTime = null;
    });
    _lastHandledTranscriptionError = null;
  }

  Future<void> _openInputScreen({required bool autoStartRecording}) async {
    AppHaptics.light();
    final audioState = context.read<AudioBloc>().state;
    if (audioState.isRecording) {
      context.read<AudioBloc>().add(const AudioCancelRecording());
    }
    await Navigator.of(context).push(
      journalPageRoute(
        builder: (_) => EmotionInputScreen(
          autoStartRecording: autoStartRecording,
        ),
        fromBottom: true,
      ),
    );
  }

  @override
  void dispose() {
    _quoteAutoSwitchTimer?.cancel();
    _quoteOpacity.dispose();
    // 页面销毁时确保解除防息屏，避免残留
    WakelockPlus.disable();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    String greeting = _l10n.homeGreetingEvening;
    final hour = now.hour;
    if (hour < 12) {
      greeting = _l10n.homeGreetingMorning;
    } else if (hour < 18) {
      greeting = _l10n.homeGreetingAfternoon;
    }

    return Scaffold(
      body: SizedBox.expand(
        child: Stack(
          children: [
            const Positioned.fill(child: LakeBackdrop()),
            BlocListener<AudioBloc, AudioState>(
              listener: (context, audioState) {
                // 录音中或转写处理中，保持屏幕常亮；其余状态恢复正常息屏
                final needsWakelock =
                    audioState.isRecording || audioState.isProcessing;
                WakelockPlus.toggle(enable: needsWakelock);
                final isCurrentRoute =
                    ModalRoute.of(context)?.isCurrent ?? false;
                if (!isCurrentRoute) return;
                // 录音完成后处理
                if (audioState.isCompleted && audioState.audioPath != null) {
                  _handleRecordComplete(audioState.audioPath!);
                }

                // 显示错误
                if (audioState.hasError && audioState.errorMessage != null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Row(
                        children: [
                          const Icon(Icons.error_outline,
                              color: AppColors.danger, size: 20),
                          const SizedBox(width: 8),
                          Flexible(
                              child: Text(JournalCopy.of(context)
                                  .text(audioState.errorMessage!))),
                        ],
                      ),
                      duration: const Duration(seconds: 3),
                    ),
                  );
                }
              },
              child: BlocListener<RecordBloc, RecordState>(
                listener: (context, recordState) async {
                  if (recordState.needsTranscriptionAuth) {
                    final path = _completedAudioPath;
                    if (path == null) return;
                    final allowed = await AIAuthDialog.ensure(
                        context, context.read<RecordBloc>().aiAuthService,
                        allowManualInput: true);
                    if (allowed &&
                        context.mounted &&
                        path == _completedAudioPath) {
                      context.read<RecordBloc>().add(RecordTranscribe(path));
                    }
                    return;
                  }
                  // ── NVC分析完成 ───────────────────────────────────────────
                  // 注意：此处不能先检查 isCurrentRoute。
                  // NVCAnalyzingModal 用 showModalBottomSheet 展示，会把一个新路由
                  // 压栈，导致 home 路由 isCurrent == false。若先检查会直接 return，
                  // 分析动画弹窗永远不会关闭。
                  //
                  // 必须检查 _completedAudioPath != null，否则当用户从
                  // EmotionInputScreen 触发 NVC 时，HomeScreen 的 BlocListener
                  // 也会响应同一个 analyzed 状态，错误地 pop 掉 EmotionInputScreen
                  // 弹出的 NVCConfirmationModal，导致记录无法保存。
                  if (recordState.isAnalyzed &&
                      recordState.nvcAnalysis != null &&
                      _completedAudioPath != null) {
                    // 用标志位防止 BLoC 多次触发时重复弹出确认页
                    if (_isShowingNVCConfirmation) return;
                    _isShowingNVCConfirmation = true;

                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (!mounted) return;
                      // 先关闭分析加载动画弹窗
                      if (Navigator.of(context).canPop()) {
                        Navigator.of(context).pop();
                      }
                      // 再等一帧让路由栈更新完成，再显示确认弹窗
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (!mounted) return;
                        final messenger = ScaffoldMessenger.of(context);
                        final recordBloc = context.read<RecordBloc>();
                        // 优先使用用户编辑后的转写文本，其次流式转写，最后RecordBloc的转写
                        final audioState = context.read<AudioBloc>().state;
                        final transcription = _editedTranscription ??
                            audioState.realtimeTranscription ??
                            recordState.transcription ??
                            '';
                        NVCConfirmationModal.show(
                          context: context,
                          initialAnalysis: recordState.nvcAnalysis!,
                          transcription: transcription,
                          initialDateTime: _selectedRecordDateTime,
                          onRevert: () {
                            _handleProcessingModeSelected(
                                ProcessingMode.onlyRecord);
                          },
                        ).then((result) {
                          _isShowingNVCConfirmation = false;
                          final modalResult = result;
                          final confirmedAnalysis = modalResult?.analysis;
                          final effectiveTranscription = transcription.trim();
                          if (modalResult != null &&
                              modalResult.action == NVCModalAction.confirm &&
                              confirmedAnalysis != null &&
                              effectiveTranscription.isNotEmpty) {
                            messenger.showSnackBar(
                              SnackBar(
                                content: Row(
                                  children: [
                                    const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                                AppColors.bgPrimary),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(_l10n.homeSavingRecord),
                                  ],
                                ),
                                duration: const Duration(seconds: 2),
                              ),
                            );
                            recordBloc.add(
                              RecordCreateQuickNote(
                                audioPath: _completedAudioPath,
                                mode: ProcessingMode.withNVC,
                                transcription: effectiveTranscription,
                                nvcAnalysis: confirmedAnalysis,
                                createdAt: modalResult.selectedDateTime,
                                deepAnalyses: modalResult.deepAnalyses,
                              ),
                            );
                          } else if (modalResult?.action ==
                              NVCModalAction.delete) {
                            // 用户选择了删除，清理音频文件
                            messenger.showSnackBar(
                              SnackBar(
                                content: Row(
                                  children: [
                                    const Icon(Icons.cancel_outlined,
                                        color: AppColors.textSecondary,
                                        size: 20),
                                    const SizedBox(width: 8),
                                    Text(_l10n.homeSaveCancelled),
                                  ],
                                ),
                                duration: const Duration(seconds: 2),
                              ),
                            );
                            _clearCompletedAudio();
                          }
                        });
                      });
                    });
                    return;
                  }

                  // 其他处理需要 home 路由处于栈顶（非 NVC 分析分支）
                  final isCurrentRoute =
                      ModalRoute.of(context)?.isCurrent ?? false;
                  if (!isCurrentRoute) return;

                  // 处理AI授权请求
                  if (recordState.status == RecordStatus.needsAIAuth) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      // 先关闭分析加载动画弹窗
                      if (Navigator.of(context).canPop()) {
                        Navigator.of(context).pop();
                      }
                      if (ModalRoute.of(context)?.isCurrent ?? false) {
                        _handleAIAuthRequest(context, recordState);
                      }
                    });
                  }

                  if (recordState.hasTranscriptionError &&
                      recordState.transcriptionErrorMessage != null &&
                      _completedAudioPath != null &&
                      recordState.transcriptionErrorMessage !=
                          _lastHandledTranscriptionError) {
                    _lastHandledTranscriptionError =
                        recordState.transcriptionErrorMessage;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Row(
                          children: [
                            const Icon(Icons.error_outline,
                                color: AppColors.danger, size: 20),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(JournalCopy.of(context).text(
                                  recordState.transcriptionErrorMessage!)),
                            ),
                          ],
                        ),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  }

                  // 处理NVC分析错误
                  // 添加防重复机制：只在有新错误且弹窗未显示时触发
                  if (recordState.hasError &&
                      recordState.errorMessage != null &&
                      _completedAudioPath != null &&
                      !_isShowingErrorDialog &&
                      recordState.errorMessage != _lastHandledError) {
                    _isShowingErrorDialog = true;
                    _lastHandledError = recordState.errorMessage;
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      // 先关闭分析加载动画弹窗
                      if (Navigator.of(context).canPop()) {
                        Navigator.of(context).pop();
                      }
                      if (ModalRoute.of(context)?.isCurrent ?? false) {
                        final transcription = recordState.transcription;
                        NVCErrorDialog.show(context: context).then((action) {
                          _isShowingErrorDialog = false;
                          if (action == NVCErrorAction.retry) {
                            // 清除错误记录，允许重试失败后再次显示错误
                            _lastHandledError = null;
                            // 立即重试NVC分析
                            if (transcription != null &&
                                transcription.isNotEmpty) {
                              if (!context.mounted) return;
                              context
                                  .read<RecordBloc>()
                                  .add(RecordAnalyzeNVC(transcription));
                            }
                          } else if (action == NVCErrorAction.saveText) {
                            // 保存为仅文本记录
                            _handleProcessingModeSelected(
                                ProcessingMode.onlyRecord);
                          }
                        });
                      } else {
                        _isShowingErrorDialog = false;
                      }
                    });
                  }

                  if (recordState.isSuccess &&
                      recordState.latestRecord != null) {
                    if (_completedAudioPath != null ||
                        _editedTranscription != null ||
                        _selectedRecordDateTime != null) {
                      _clearCompletedAudio();
                    }
                    ScaffoldMessenger.of(context).hideCurrentSnackBar();
                    AppHaptics.light();
                    showJournalSnackBar(
                      context,
                      _l10n.homeRecordSaved,
                      icon: Icons.check_circle_rounded,
                      iconColor: AppColors.success,
                    );
                  }
                },
                child: SafeArea(
                    child: LayoutBuilder(
                        builder: (context, box) =>
                            _journal(box, now, greeting))),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _journal(BoxConstraints box, DateTime now, String greeting) {
    final compact = box.maxHeight < 610;
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final tight = box.maxHeight < 500 || scale > 1.25;
    final text = _quotesLoaded ? _quoteText : '';
    final mist = tight || text.length > (compact ? 26 : 38);
    final content =
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Text(greeting,
                style: AppTypography.tabPageTitle
                    .copyWith(fontSize: compact ? 24 : 28)),
            Text(MaterialLocalizations.of(context).formatMonthYear(now),
                style: AppTypography.homeDate),
          ]),
      SizedBox(height: compact ? 10 : 22),
      _buildWeekStrip(now),
      SizedBox(height: tight ? 12 : box.maxHeight * .07),
      DecoratedBox(
          decoration: BoxDecoration(
              color: mist ? const Color(0xe6fffaf1) : Colors.transparent,
              borderRadius: BorderRadius.circular(20)),
          child: Padding(
              padding: EdgeInsets.symmetric(vertical: tight ? 10 : 8),
              child: _buildQuoteSection(compact))),
    ]);
    return Center(
        child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(children: [
              Expanded(
                  child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(24, compact ? 12 : 26, 24, 12),
                child: content,
              )),
              Padding(
                  padding: EdgeInsets.fromLTRB(24, 6, 24, compact ? 18 : 34),
                  child: _recordEntry()),
            ])));
  }

  Widget _buildWeekStrip(DateTime now) {
    final today = DateUtils.dateOnly(now);
    final weekStart = DateTime(now.year, now.month, now.day - now.weekday + 1);
    final weekEnd = weekStart.add(const Duration(days: 6));

    return BlocBuilder<RecordBloc, RecordState>(
      buildWhen: (previous, current) => previous.records != current.records,
      builder: (context, recordState) {
        final recordedDays = <DateTime>{};
        for (final record in recordState.records) {
          final day = DateUtils.dateOnly(record.createdAt.toLocal());
          if (!day.isBefore(weekStart) && !day.isAfter(weekEnd)) {
            recordedDays.add(day);
          }
        }

        return Row(
          children: List.generate(7, (index) {
            final date = DateTime(
                weekStart.year, weekStart.month, weekStart.day + index);
            final isToday = date == today;
            final isFuture = date.isAfter(today);
            final hasRecord = recordedDays.contains(date);
            final fullDateLabel =
                MaterialLocalizations.of(context).formatFullDate(date);

            return Expanded(
              child: Semantics(
                button: !isFuture,
                label: fullDateLabel,
                selected: isToday,
                excludeSemantics: true,
                child: Center(
                  child: JournalPressScale(
                    haptic: !isFuture,
                    pressedScale: 0.94,
                    onTap: isFuture
                        ? null
                        : () => Navigator.of(context).push(
                              journalPageRoute(
                                builder: (_) =>
                                    MoodCalendarScreen(initialDate: date),
                              ),
                            ),
                    child: Container(
                      width: 44,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: isToday ? AppColors.primary : null,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Column(
                        children: [
                          FittedBox(
                            child: Text(
                              MediaQuery.textScalerOf(context).scale(12) > 15
                                  ? MaterialLocalizations.of(context)
                                      .narrowWeekdays[date.weekday % 7]
                                  : _l10n.getWeekday(index + 1),
                              style: AppTypography.recordsMeta.copyWith(
                                height: 1.3,
                                color: isToday
                                    ? Colors.white
                                    : AppColors.textTertiary.withValues(
                                        alpha: isFuture ? 0.45 : 1.0,
                                      ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 5),
                          FittedBox(
                            child: Text(
                              date.day.toString(),
                              style: AppTypography.bodyPrimary.copyWith(
                                fontSize: 16,
                                height: 1.2,
                                fontWeight:
                                    isToday ? FontWeight.w700 : FontWeight.w500,
                                color: isToday
                                    ? Colors.white
                                    : AppColors.warmInk.withValues(
                                        alpha: isFuture ? 0.42 : 1.0,
                                      ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          SizedBox(
                            height: 4.5,
                            child: hasRecord
                                ? Container(
                                    width: 4.5,
                                    height: 4.5,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: isToday
                                          ? Colors.white.withValues(alpha: 0.9)
                                          : AppColors.primary,
                                    ),
                                  )
                                : null,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }

  Widget _buildQuoteSection(bool compact) {
    if (!_quotesLoaded) return const SizedBox(height: 60);
    final text = _quoteText;
    final canSwitch = _quotes.length > 1;
    return Semantics(
        button: canSwitch,
        child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: canSwitch
                ? () {
                    AppHaptics.selection();
                    _switchToNextQuote();
                    _startQuoteAutoSwitch();
                  }
                : null,
            child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Column(children: [
                  const Icon(Icons.format_quote_rounded,
                      size: 32, color: Color(0xffba8753)),
                  SizedBox(height: compact ? 4 : 10),
                  FadeTransition(
                      opacity: _quoteOpacity,
                      child: Text(text,
                          textAlign: TextAlign.center,
                          style: AppTypography.quoteBody.copyWith(
                              fontSize: compact ? 20 : 22,
                              height: 1.65,
                              letterSpacing: 0.2,
                              color: AppColors.warmInk))),
                ]))));
  }

  Widget _recordEntry() {
    return Material(
        color: const Color(0xfffffdf7),
        borderRadius: BorderRadius.circular(36),
        elevation: 2,
        shadowColor: const Color(0x33405a60),
        clipBehavior: Clip.antiAlias,
        child: Row(children: [
          Expanded(
              child: InkWell(
                  onTap: () => _openInputScreen(autoStartRecording: false),
                  child: Padding(
                      padding: const EdgeInsets.fromLTRB(21, 20, 6, 20),
                      child: Row(children: [
                        const Icon(Icons.edit_outlined,
                            color: AppColors.primary, size: 22),
                        const SizedBox(width: 12),
                        Flexible(
                            child: Text(_l10n.homeRecordPrompt,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.bodySecondary
                                    .copyWith(height: 1.35)))
                      ])))),
          Padding(
              padding: const EdgeInsets.all(8),
              child: BlocBuilder<AudioBloc, AudioState>(
                  buildWhen: (a, b) => a.isRecording != b.isRecording,
                  builder: (context, state) => Semantics(
                      hint: _l10n.homeOpenVoiceInputHint,
                      child: IconButton.filled(
                          tooltip: _l10n.homeStartVoiceRecord,
                          style: IconButton.styleFrom(
                              backgroundColor: state.isRecording
                                  ? AppColors.recording
                                  : AppColors.primary,
                              foregroundColor: Colors.white,
                              minimumSize: const Size.square(50)),
                          onPressed: () =>
                              _openInputScreen(autoStartRecording: true),
                          icon: Icon(
                              state.isRecording
                                  ? Icons.graphic_eq_rounded
                                  : Icons.mic_rounded,
                              size: 26))))),
        ]));
  }
}
