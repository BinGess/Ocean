import 'package:mindflow/l10n/journal_copy.dart';
import 'package:mindflow/presentation/widgets/journal_ui.dart';
import 'package:mindflow/core/audio/voice_wav.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/di/injection.dart';
import '../../../core/services/ai_auth_service.dart';
import '../../../core/services/sarah_companion_service.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_typography.dart';
import '../../../domain/entities/record.dart';
import '../../../domain/entities/nvc_analysis.dart';
import '../../../domain/entities/deep_analysis_result.dart';
import '../../../l10n/app_localizations.dart';
import '../../bloc/audio/audio_bloc.dart';
import '../../bloc/audio/audio_event.dart';
import '../../bloc/audio/audio_state.dart';
import '../../bloc/record/record_bloc.dart';
import '../../bloc/record/record_event.dart';
import '../../bloc/record/record_state.dart';
import '../../widgets/ai_auth_dialog.dart';
import '../../widgets/nvc_analyzing_modal.dart';
import '../../widgets/nvc_error_dialog.dart';
import '../../widgets/record_date_time_picker.dart';
import '../../widgets/sarah_avatar.dart';
import '../record_detail/record_detail_screen.dart';
import '../settings/settings_screen.dart';

enum _PendingSubmitAction {
  none,
  saveOnly,
  analyzeNvc,
}

class EmotionInputScreen extends StatefulWidget {
  final bool autoStartRecording;

  const EmotionInputScreen({
    super.key,
    this.autoStartRecording = false,
  });

  @override
  State<EmotionInputScreen> createState() => _EmotionInputScreenState();
}

class _EmotionInputScreenState extends State<EmotionInputScreen>
    with TickerProviderStateMixin {
  final TextEditingController _textController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  late final AnimationController _recordingFxController;
  AudioBloc? _audioBloc;

  bool _didAutoStartRecording = false;
  bool _requestedAutoPermission = false;
  bool _pendingManualStartAfterPermission = false;
  bool _waitingOfflineTranscription = false;
  bool _isSubmittingRecord = false;
  bool _isAnalyzingNVC = false;
  bool _isAnalyzingModalVisible = false;
  bool _openDetailAfterAnalyzeSave = false;
  bool _isVoiceInputMode = false;
  String _voicePrefixText = '';
  String? _latestAudioPath;
  String? _lastAudioError;
  // 用户手动通过日期选择器选择的时间；null 表示未手动选过，保存时取 DateTime.now()
  DateTime? _manuallyPickedDateTime;
  _PendingSubmitAction _pendingSubmitAction = _PendingSubmitAction.none;

  AppLocalizations get _l10n => AppLocalizations.of(context)!;

  @override
  void initState() {
    super.initState();
    _recordingFxController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    _textController.addListener(_onTextChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // 语音模式自动开录时不抢弹软键盘，给波形和实时转写留出完整画布
      if (!widget.autoStartRecording) {
        _focusNode.requestFocus();
      }
      _tryAutoStartRecording();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _audioBloc = context.read<AudioBloc>();
  }

  @override
  void dispose() {
    final audioState = _audioBloc?.state;
    if (audioState?.isRecording == true ||
        (_audioBloc?.isConnecting ?? false)) {
      _audioBloc?.add(const AudioCancelRecording());
    }
    _textController.removeListener(_onTextChanged);
    _textController.dispose();
    _focusNode.dispose();
    _recordingFxController.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    if (!mounted) return;
    setState(() {});
  }

  String get _inputText => _textController.text.trim();

  void _setTextFromASR(String text) {
    final normalizedText = text.trim();
    if (normalizedText.isEmpty) return;
    final merged = _voicePrefixText.isEmpty
        ? normalizedText
        : '$_voicePrefixText\n$normalizedText';
    if (_textController.text == merged) return;
    _textController.value = TextEditingValue(
      text: merged,
      selection: TextSelection.collapsed(offset: merged.length),
    );
  }

  void _showHint(String message, {Color? iconColor, IconData? icon}) {
    showJournalSnackBar(
      context,
      message,
      icon: icon ?? Icons.info_outline,
      iconColor: iconColor ?? AppColors.warning,
    );
  }

  void _tryAutoStartRecording() {
    if (!widget.autoStartRecording || _didAutoStartRecording) return;
    final audioState = context.read<AudioBloc>().state;
    if (!audioState.hasPermission) {
      if (!_requestedAutoPermission) {
        _requestedAutoPermission = true;
        context.read<AudioBloc>().add(const AudioRequestPermission());
      }
      return;
    }
    _requestedAutoPermission = false;
    _didAutoStartRecording = true;
    _startRecording();
  }

  bool _checkingConsent = false;
  Future<void> _startRecording() async {
    if (_checkingConsent || _waitingOfflineTranscription) return;
    _checkingConsent = true;
    try {
      final allowed = await AIAuthDialog.ensure(
          context, context.read<RecordBloc>().aiAuthService,
          allowManualInput: true);
      if (!mounted) return;
      if (!allowed) {
        _pendingManualStartAfterPermission = false;
        _isVoiceInputMode = false;
        _focusNode.requestFocus();
        return;
      }
    } finally {
      _checkingConsent = false;
    }
    final audioState = context.read<AudioBloc>().state;
    if (audioState.isRecording) return;
    if (!audioState.hasPermission) {
      _pendingManualStartAfterPermission = true;
      context.read<AudioBloc>().add(const AudioRequestPermission());
      _showHint(_l10n.emotionGrantPermissionFirst);
      return;
    }
    _pendingManualStartAfterPermission = false;
    _latestAudioPath = null;
    _waitingOfflineTranscription = false;
    _isVoiceInputMode = true;
    _voicePrefixText = _textController.text.trim();
    // 重置声波包络状态，每次录音从轻柔呼吸态平滑展开
    _displayAmplitude = 0.0;
    _barLevels.fillRange(0, _kBarCount, 0.08);
    _wavePhase = 0.0;
    AppHaptics.light();
    _focusNode.unfocus();
    context.read<AudioBloc>().add(const AudioStartStreamingRecording());
  }

  void _stopRecording(AudioState audioState) {
    if (!audioState.isRecording) return;
    AppHaptics.light();
    _isVoiceInputMode = false;
    if (audioState.isStreamingRecording) {
      context.read<AudioBloc>().add(const AudioFinalizeStreaming());
    } else {
      context.read<AudioBloc>().add(const AudioStopRecording());
    }
  }

  void _toggleRecording(AudioState audioState) {
    if (audioState.isRecording) {
      _stopRecording(audioState);
    } else {
      _startRecording();
    }
  }

  void _submitOnlyRecord() {
    final text = _inputText;
    if (text.isEmpty) {
      _showHint(_l10n.emotionEnterContentBeforeSave);
      return;
    }

    setState(() {
      _isSubmittingRecord = true;
    });

    context.read<RecordBloc>().add(
          RecordCreateQuickNote(
            audioPath: _latestAudioPath,
            mode: ProcessingMode.onlyRecord,
            transcription: text,
            // 优先用用户手动选定的时间；未选则取当前时刻（保存时），
            // 避免用打开页面的时刻作为记录时间（录了很长的音时会相差几分钟）
            createdAt: _manuallyPickedDateTime ?? DateTime.now(),
          ),
        );
  }

  Future<void> _pickRecordDateTime() async {
    final pickedDateTime = await showRecordDateTimePicker(
      context: context,
      initialDateTime: _manuallyPickedDateTime ?? DateTime.now(),
    );

    if (pickedDateTime == null || !mounted) {
      return;
    }

    setState(() {
      _manuallyPickedDateTime = pickedDateTime;
    });
  }

  void _showAnalyzingModal(String transcription) {
    if (_isAnalyzingModalVisible) return;
    _isAnalyzingModalVisible = true;
    NVCAnalyzingModal.show(
      context: context,
      transcription: transcription,
    ).then((_) {
      _isAnalyzingModalVisible = false;
    });
  }

  void _hideAnalyzingModal() {
    if (!_isAnalyzingModalVisible) return;
    _isAnalyzingModalVisible = false;
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  void _startNVCAnalyze() {
    final text = _inputText;
    if (text.isEmpty) {
      _showHint(_l10n.emotionEnterContentBeforeAnalyze);
      return;
    }

    setState(() {
      _isAnalyzingNVC = true;
    });

    _showAnalyzingModal(text);
    context.read<RecordBloc>().add(RecordAnalyzeNVC(text));
  }

  Future<void> _handleAIAuthRequest(RecordState state) async {
    final result = await AIAuthDialog.show(context: context);
    if (!mounted) return;

    if (result == true) {
      await getIt<AIAuthService>().grant();
      if (!mounted) return;
      final text = _inputText;
      if (text.isEmpty) {
        setState(() => _isAnalyzingNVC = false);
        _showHint(_l10n.emotionEmptyInputCannotContinue);
        return;
      }
      _showAnalyzingModal(text);
      context.read<RecordBloc>().add(RecordAnalyzeNVC(text));
      return;
    }

    setState(() => _isAnalyzingNVC = false);
    _showAuthDeniedGuidance();
  }

  void _showAuthDeniedGuidance() {
    showJournalSnackBar(
      context,
      _l10n.aiNeedsAuthSnackbar,
      icon: Icons.info_outline,
      iconColor: AppColors.warning,
      duration: const Duration(seconds: 4),
      action: SnackBarAction(
        label: _l10n.goToSettings,
        textColor: AppColors.accentWarm,
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const SettingsScreen()),
          );
        },
      ),
    );
  }

  void _saveWithNVCAnalysis(
    NVCAnalysis analysis, {
    DateTime? createdAt,
    String? transcription,
    List<DeepAnalysisResult> deepAnalyses = const [],
  }) {
    final text = (transcription ?? _inputText).trim();
    if (text.isEmpty) {
      _showHint(_l10n.emotionEmptyInputCannotSave);
      return;
    }

    setState(() {
      _isSubmittingRecord = true;
    });
    context.read<RecordBloc>().add(
          RecordCreateQuickNote(
            audioPath: _latestAudioPath,
            mode: ProcessingMode.withNVC,
            selectedMoods: analysis.feelings.map((f) => f.feeling).toList(),
            transcription: text,
            nvcAnalysis: analysis,
            createdAt: createdAt ?? _manuallyPickedDateTime ?? DateTime.now(),
            deepAnalyses: deepAnalyses,
          ),
        );
  }

  void _tryExecutePendingSubmit() {
    if (_pendingSubmitAction == _PendingSubmitAction.none) return;
    if (_waitingOfflineTranscription) return;

    final action = _pendingSubmitAction;
    _pendingSubmitAction = _PendingSubmitAction.none;

    if (action == _PendingSubmitAction.saveOnly) {
      _submitOnlyRecord();
    } else if (action == _PendingSubmitAction.analyzeNvc) {
      _startNVCAnalyze();
    }
  }

  void _onTapComplete(AudioState audioState) {
    if (_isSubmittingRecord || _isAnalyzingNVC) return;
    if (audioState.isRecording) {
      _pendingSubmitAction = _PendingSubmitAction.saveOnly;
      _stopRecording(audioState);
      return;
    }
    _submitOnlyRecord();
  }

  void _onTapAnalyze(AudioState audioState) {
    if (_isSubmittingRecord || _isAnalyzingNVC) return;
    if (audioState.isRecording) {
      _pendingSubmitAction = _PendingSubmitAction.analyzeNvc;
      _stopRecording(audioState);
      return;
    }
    _startNVCAnalyze();
  }

  Future<void> _handleAudioState(AudioState audioState) async {
    if (audioState.status == RecordingStatus.needsAIAuth) {
      await _startRecording();
      return;
    }
    _tryAutoStartRecording();
    if (_pendingManualStartAfterPermission && audioState.hasPermission) {
      _startRecording();
    }
    if (audioState.isRecording) {
      if (!_recordingFxController.isAnimating) {
        _recordingFxController.repeat();
      }
    } else if (_recordingFxController.isAnimating) {
      _recordingFxController.stop();
      _recordingFxController.value = 0;
    }

    final transcription = audioState.realtimeTranscription?.trim();
    if (_isVoiceInputMode &&
        audioState.isRecording &&
        transcription != null &&
        transcription.isNotEmpty) {
      _setTextFromASR(transcription);
    }

    if (audioState.isCompleted && audioState.audioPath != null) {
      _latestAudioPath = audioState.audioPath;
      final streamText = audioState.realtimeTranscription?.trim() ?? '';
      if (streamText.isEmpty) {
        setState(() => _waitingOfflineTranscription = true);
        final valid = await VoiceWav.canTranscribe(audioState.audioPath!);
        if (!mounted || _latestAudioPath != audioState.audioPath) return;
        if (!valid) {
          _latestAudioPath = null;
          setState(() => _waitingOfflineTranscription = false);
          _pendingSubmitAction = _PendingSubmitAction.none;
          _showHint(_l10n.homeContentTooShortRetry);
          return;
        }
        context.read<RecordBloc>().add(RecordTranscribe(audioState.audioPath!));
      } else {
        _setTextFromASR(streamText);
      }
      _tryExecutePendingSubmit();
    }

    if (audioState.hasError &&
        audioState.errorMessage != null &&
        audioState.errorMessage != _lastAudioError) {
      _lastAudioError = audioState.errorMessage;
      _showHint(JournalCopy.of(context).text(audioState.errorMessage!),
          icon: Icons.error_outline, iconColor: AppColors.danger);
    }
  }

  Future<void> _handleRecordState(RecordState recordState) async {
    if (_waitingOfflineTranscription) {
      if (recordState.needsTranscriptionAuth) {
        final path = _latestAudioPath;
        final allowed = await AIAuthDialog.ensure(
            context, context.read<RecordBloc>().aiAuthService,
            allowManualInput: true);
        if (!mounted || path != _latestAudioPath) return;
        if (allowed && path != null) {
          context.read<RecordBloc>().add(RecordTranscribe(path));
        } else {
          _pendingSubmitAction = _PendingSubmitAction.none;
          _latestAudioPath = null;
          setState(() => _waitingOfflineTranscription = false);
          _focusNode.requestFocus();
        }
        return;
      }
      final transcribed = recordState.transcription?.trim();
      if (transcribed != null &&
          transcribed.isNotEmpty &&
          transcribed != '正在转写中...') {
        setState(() => _waitingOfflineTranscription = false);
        _setTextFromASR(transcribed);
        _tryExecutePendingSubmit();
      } else if (recordState.hasTranscriptionError) {
        setState(() => _waitingOfflineTranscription = false);
        _pendingSubmitAction = _PendingSubmitAction.none;
        _showHint(
          recordState.transcriptionErrorMessage ??
              _l10n.emotionTranscriptionManualFallback,
          icon: Icons.error_outline,
          iconColor: AppColors.danger,
        );
      }
    }

    if (recordState.status == RecordStatus.needsAIAuth && _isAnalyzingNVC) {
      _hideAnalyzingModal();
      _handleAIAuthRequest(recordState);
      return;
    }

    if (recordState.status == RecordStatus.analyzed &&
        recordState.nvcAnalysis != null &&
        _isAnalyzingNVC) {
      _hideAnalyzingModal();
      setState(() => _isAnalyzingNVC = false);
      final analyzedText = _inputText;
      final languageCode = Localizations.localeOf(context).languageCode;
      final enriched = await SarahCompanionService.resolve().enrichFreshAnalysis(
        recordState.nvcAnalysis!,
        analyzedText,
        languageCode: languageCode,
        now: _manuallyPickedDateTime ?? DateTime.now(),
      );
      if (!mounted) return;
      _openDetailAfterAnalyzeSave = true;
      _saveWithNVCAnalysis(
        enriched,
        createdAt: _manuallyPickedDateTime ?? DateTime.now(),
        transcription: analyzedText,
      );
      return;
    }

    if (recordState.status == RecordStatus.error) {
      if (_isAnalyzingNVC) {
        _hideAnalyzingModal();
        setState(() => _isAnalyzingNVC = false);
        NVCErrorDialog.show(context: context).then((action) {
          if (!mounted || action == null) return;
          if (action == NVCErrorAction.retry) {
            _startNVCAnalyze();
          } else if (action == NVCErrorAction.saveText) {
            _submitOnlyRecord();
          }
        });
        return;
      }
      if (_isSubmittingRecord) {
        _openDetailAfterAnalyzeSave = false;
        setState(() => _isSubmittingRecord = false);
        _showHint(
            JournalCopy.of(context)
                .text(recordState.errorMessage ?? _l10n.saveFailedRetry),
            icon: Icons.error_outline,
            iconColor: AppColors.danger);
      }
      return;
    }

    if (recordState.status == RecordStatus.success &&
        recordState.latestRecord != null &&
        _isSubmittingRecord) {
      final openDetail = _openDetailAfterAnalyzeSave;
      final savedRecord = recordState.latestRecord!;
      _openDetailAfterAnalyzeSave = false;
      setState(() => _isSubmittingRecord = false);
      AppHaptics.light();
      if (openDetail) {
        final recordBloc = context.read<RecordBloc>();
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => BlocProvider<RecordBloc>.value(
              value: recordBloc,
              child: RecordDetailScreen(record: savedRecord),
            ),
          ),
        );
        return;
      }
      _showHint(_l10n.homeRecordSaved,
          icon: Icons.check_circle_rounded, iconColor: AppColors.success);
      final nav = Navigator.of(context);
      nav.pop(true);
    }
  }

  String _formatRecordingDuration(double seconds) {
    final totalSeconds = seconds.isFinite && seconds > 0 ? seconds.floor() : 0;
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final audioState = context.watch<AudioBloc>().state;
    final isBusy = _isSubmittingRecord ||
        _isAnalyzingNVC ||
        audioState.isProcessing ||
        _waitingOfflineTranscription;
    final isRecording = audioState.isRecording;
    final hasContent = _inputText.isNotEmpty;
    final charCount = _inputText.characters.length;
    final isKeyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 40;

    return MultiBlocListener(
      listeners: [
        BlocListener<AudioBloc, AudioState>(
          listener: (_, state) => _handleAudioState(state),
        ),
        BlocListener<RecordBloc, RecordState>(
          listener: (_, state) => _handleRecordState(state),
        ),
      ],
      child: Scaffold(
        backgroundColor: AppColors.bgPrimary,
        appBar: journalBar(_l10n.emotionInputTitle, actions: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: IconButton(
              onPressed: _pickRecordDateTime,
              tooltip: _l10n.recordPickSaveDateTooltip,
              style: IconButton.styleFrom(
                backgroundColor: _manuallyPickedDateTime != null
                    ? AppColors.navPill
                    : Colors.transparent,
                foregroundColor: _manuallyPickedDateTime != null
                    ? AppColors.primaryDark
                    : AppColors.primary,
                minimumSize: const Size.square(42),
              ),
              icon: const Icon(Icons.calendar_month_rounded, size: 22),
            ),
          ),
        ]),
        resizeToAvoidBottomInset: true,
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: AppColors.warmPageBackgroundGradient,
              stops: [0.0, 0.58, 1.0],
            ),
          ),
          child: SafeArea(
            child: Column(
              children: [
                if (_manuallyPickedDateTime != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Material(
                        color: AppColors.bgCard,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                          side: const BorderSide(
                            color: AppColors.borderLight,
                            width: 0.8,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: _pickRecordDateTime,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.schedule_rounded,
                                  size: 15,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    formatRecordDateTime(
                                      _manuallyPickedDateTime!,
                                      languageCode:
                                          Localizations.localeOf(context)
                                              .languageCode,
                                    ),
                                    style: AppTypography.sectionSubtle.copyWith(
                                      color: AppColors.primaryDark,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                InkWell(
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: () {
                                    AppHaptics.selection();
                                    setState(
                                        () => _manuallyPickedDateTime = null);
                                  },
                                  child: const Padding(
                                    padding: EdgeInsets.all(2),
                                    child: Icon(
                                      Icons.close_rounded,
                                      size: 15,
                                      color: AppColors.textTertiary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                // ── 温润手账纸页主体 ────────────────────────────────────────
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      _manuallyPickedDateTime == null ? 6 : 0,
                      16,
                      10,
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFDF9),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: isRecording
                              ? AppColors.primary.withValues(alpha: 0.32)
                              : AppColors.borderLight,
                          width: isRecording ? 1.1 : 0.9,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.shadowWarm.withValues(alpha: 0.08),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                          BoxShadow(
                            color: AppColors.shadowWarm.withValues(alpha: 0.03),
                            blurRadius: 3,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(21),
                        child: Stack(
                          children: [
                            // 信纸横线 + 淡装订线 + 纸面纤维微粒
                            const Positioned.fill(
                              child: IgnorePointer(
                                child: CustomPaint(
                                  painter: _JournalPaperPainter(
                                    lineHeight: 29.0,
                                    topPadding: 20.0,
                                  ),
                                ),
                              ),
                            ),
                            // 书写区
                            Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(22, 14, 20, 34),
                              child: TextField(
                                controller: _textController,
                                focusNode: _focusNode,
                                autofocus: !widget.autoStartRecording,
                                keyboardType: TextInputType.multiline,
                                textInputAction: TextInputAction.newline,
                                maxLines: null,
                                expands: true,
                                textAlignVertical: TextAlignVertical.top,
                                cursorColor: AppColors.primary,
                                cursorWidth: 1.8,
                                cursorRadius: const Radius.circular(2),
                                style: AppTypography.transcriptionBody.copyWith(
                                  fontSize: 18,
                                  color: AppColors.warmInk,
                                  height: 29.0 / 18.0,
                                ),
                                decoration: InputDecoration(
                                  filled: false,
                                  fillColor: Colors.transparent,
                                  hintText: _l10n.emotionInputHint,
                                  hintStyle: const TextStyle(
                                    fontSize: 16,
                                    color: AppColors.textTertiary,
                                    height: 29.0 / 16.0,
                                    fontFamily: AppTypography.sansFamily,
                                    fontFamilyFallback: [
                                      'PingFang SC',
                                      'Roboto'
                                    ],
                                  ),
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  contentPadding:
                                      const EdgeInsets.symmetric(vertical: 6),
                                ),
                              ),
                            ),
                            // 纸页右下角微状态：字数 + 收起键盘按钮
                            Positioned(
                              right: 14,
                              bottom: 10,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (charCount > 0)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.bgPrimary
                                            .withValues(alpha: 0.85),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        '$charCount',
                                        style:
                                            AppTypography.recordsMeta.copyWith(
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                  if (isKeyboardOpen) ...[
                                    const SizedBox(width: 6),
                                    Material(
                                      color: AppColors.bgPrimary
                                          .withValues(alpha: 0.9),
                                      shape: const CircleBorder(),
                                      clipBehavior: Clip.antiAlias,
                                      child: InkWell(
                                        onTap: () {
                                          AppHaptics.selection();
                                          _focusNode.unfocus();
                                        },
                                        child: const Padding(
                                          padding: EdgeInsets.all(6),
                                          child: Icon(
                                            Icons.keyboard_hide_rounded,
                                            size: 16,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (_isSubmittingRecord ||
                    audioState.isProcessing ||
                    _waitingOfflineTranscription)
                  const LinearProgressIndicator(
                    minHeight: 2,
                    color: AppColors.primary,
                    backgroundColor: AppColors.bgCardSecondary,
                  ),
                // ── 底部温润操作台 ──────────────────────────────────────────
                _buildComposerDock(
                  audioState: audioState,
                  isRecording: isRecording,
                  isBusy: isBusy,
                  hasContent: hasContent,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildComposerDock({
    required AudioState audioState,
    required bool isRecording,
    required bool isBusy,
    required bool hasContent,
  }) {
    final actions = AnimatedOpacity(
      duration: AppMotion.of(context, const Duration(milliseconds: 180)),
      opacity: (hasContent || isRecording) ? 1.0 : 0.72,
      child: RecordActions(
        onSave: isBusy ? null : () => _onTapComplete(audioState),
        onAnalyze: isBusy ? null : () => _onTapAnalyze(audioState),
      ),
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(
        color: AppColors.bgCard.withValues(alpha: 0.92),
        border: const Border(
          top: BorderSide(color: AppColors.borderLight, width: 0.7),
        ),
      ),
      child: AnimatedSize(
        duration: AppMotion.of(context, const Duration(milliseconds: 240)),
        curve: Curves.easeOutCubic,
        alignment: Alignment.bottomCenter,
        child: isRecording
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildSarahListeningBar(),
                  const SizedBox(height: 8),
                  _buildRecordingCapsule(
                    audioState: audioState,
                    isBusy: isBusy,
                  ),
                  const SizedBox(height: 10),
                  actions,
                ],
              )
            : Row(
                children: [
                  _buildIdleMicButton(
                    audioState: audioState,
                    isBusy: isBusy,
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: actions),
                ],
              ),
      ),
    );
  }

  /// 录音中 Sarah 倾听陪伴提示条（单屏唯一插画焦点）
  Widget _buildSarahListeningBar() {
    return Row(
      children: [
        const SarahAvatar(
          pose: SarahPose.listen,
          size: 40,
          animate: true,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            _l10n.sarahListeningPrompt,
            style: AppTypography.bodySecondary.copyWith(
              fontSize: 14,
              color: AppColors.warmInk,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  /// 非录音态语音按钮：浅湖蓝柔和胶囊底，与右侧实心主按钮拉开主次层次
  Widget _buildIdleMicButton({
    required AudioState audioState,
    required bool isBusy,
  }) {
    return Tooltip(
      message: _l10n.homeStartVoiceRecord,
      child: Material(
        color: AppColors.navPill,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: BorderSide(
            color: AppColors.primary.withValues(alpha: 0.24),
            width: 1.0,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: isBusy ? null : () => _toggleRecording(audioState),
          child: SizedBox(
            width: 48,
            height: 48,
            child: Icon(
              Icons.mic_none_rounded,
              size: 23,
              color: isBusy ? AppColors.textTertiary : AppColors.primaryDark,
            ),
          ),
        ),
      ),
    );
  }

  /// 录音态沉浸式声波舱：呼吸红点 + 计时 + 有机律动音柱 + 呼吸光晕停止按钮
  Widget _buildRecordingCapsule({
    required AudioState audioState,
    required bool isBusy,
  }) {
    final reducedMotion = AppMotion.reduced(context);

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
      decoration: BoxDecoration(
        color: AppColors.bgPrimary,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.22),
          width: 0.9,
        ),
      ),
      child: Row(
        children: [
          // 呼吸状态红点 + 实时录音时长
          AnimatedBuilder(
            animation: _recordingFxController,
            builder: (context, _) {
              final pulse = reducedMotion
                  ? 1.0
                  : 0.45 +
                      0.55 *
                          (0.5 +
                              0.5 *
                                  math.sin(_recordingFxController.value *
                                      2 *
                                      math.pi));
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.recording.withValues(alpha: pulse),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.recording
                              .withValues(alpha: pulse * 0.35),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    _formatRecordingDuration(audioState.duration),
                    style: AppTypography.bodySecondary.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.warmInk,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(width: 10),
          // 居中律动声波音柱
          Expanded(
            child: _buildVoiceWaveform(
              isRecording: true,
              targetAmplitude: audioState.amplitude,
            ),
          ),
          const SizedBox(width: 10),
          // 带柔和呼吸光晕的停止录音按钮
          _buildStopRecordingButton(
            audioState: audioState,
            isBusy: isBusy,
            reducedMotion: reducedMotion,
          ),
        ],
      ),
    );
  }

  Widget _buildStopRecordingButton({
    required AudioState audioState,
    required bool isBusy,
    required bool reducedMotion,
  }) {
    return Tooltip(
      message: _l10n.stopVoice,
      child: SizedBox(
        width: 44,
        height: 44,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (!reducedMotion)
              AnimatedBuilder(
                animation: _recordingFxController,
                builder: (context, _) {
                  final t = _recordingFxController.value;
                  final scale = 0.88 + t * 0.42;
                  final opacity = (1.0 - t) * 0.28;
                  return Transform.scale(
                    scale: scale,
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.recording.withValues(alpha: opacity),
                      ),
                    ),
                  );
                },
              ),
            Material(
              color: AppColors.recording,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: isBusy ? null : () => _toggleRecording(audioState),
                child: const SizedBox(
                  width: 38,
                  height: 38,
                  child: Icon(
                    Icons.stop_rounded,
                    size: 20,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── 有机律动音柱声波状态（快起缓落包络 + 中心对称高斯分布）───────────────
  static const int _kBarCount = 25;
  double _displayAmplitude = 0.0;
  double _wavePhase = 0.0;
  final List<double> _barLevels = List<double>.filled(_kBarCount, 0.08);

  void _stepAudioBars(double targetAmp) {
    // 音量快起缓落（Attack 0.30 / Release 0.11），开口立刻跟手、收尾优雅柔和
    final clamped = targetAmp.clamp(0.0, 1.0);
    final rate = clamped > _displayAmplitude ? 0.30 : 0.11;
    _displayAmplitude += (clamped - _displayAmplitude) * rate;
    _wavePhase += 0.11 + _displayAmplitude * 0.12;

    const center = (_kBarCount - 1) / 2.0;
    for (int i = 0; i < _kBarCount; i++) {
      final normDist = (i - center) / center; // -1.0 ~ 1.0
      // 中心饱满、两侧柔缓衰减的高斯窗口
      final envelope = math.exp(-normDist * normDist * 2.1);

      // 多相行波叠加：即使在停顿间隙也有轻盈呼吸感，绝不死成一条直线
      final breathe = 0.12 +
          0.07 * math.sin(_wavePhase * 0.65 + i * 0.42) +
          0.04 * math.cos(_wavePhase * 0.42 - i * 0.28);

      final voiceEnergy = _displayAmplitude *
          (0.62 +
              0.38 *
                  (0.5 +
                      0.5 *
                          math.sin(_wavePhase * 1.45 + i * 0.68) *
                          math.cos(_wavePhase * 0.72 - i * 0.35)));

      final desired =
          ((breathe + voiceEnergy * 0.92) * envelope).clamp(0.08, 1.0);
      _barLevels[i] += (desired - _barLevels[i]) * 0.28;
    }
  }

  Widget _buildVoiceWaveform({
    required bool isRecording,
    required double targetAmplitude,
  }) {
    if (AppMotion.reduced(context)) {
      return SizedBox(
        height: 30,
        child: CustomPaint(
          painter: _VoiceBarsPainter(
            levels: List<double>.generate(_kBarCount, (i) {
              final d = (i - (_kBarCount - 1) / 2.0) / ((_kBarCount - 1) / 2.0);
              return (0.20 + 0.55 * math.exp(-d * d * 2.2)).clamp(0.12, 0.85);
            }),
            primaryColor: AppColors.primary,
            accentColor: AppColors.accent,
          ),
        ),
      );
    }

    return RepaintBoundary(
      child: AnimatedOpacity(
        duration: AppMotion.of(context, const Duration(milliseconds: 220)),
        opacity: isRecording ? 1.0 : 0.0,
        child: SizedBox(
          height: 32,
          child: AnimatedBuilder(
            animation: _recordingFxController,
            builder: (context, _) {
              _stepAudioBars(targetAmplitude);
              return CustomPaint(
                painter: _VoiceBarsPainter(
                  levels: List<double>.of(_barLevels),
                  primaryColor: AppColors.primary,
                  accentColor: AppColors.accent,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// 温润有机律动声波音柱绘制器：
/// 25 根圆角胶囊音柱，从湖蓝向暖陶柔和渐变，随语音实时呼吸起伏。
class _VoiceBarsPainter extends CustomPainter {
  final List<double> levels;
  final Color primaryColor;
  final Color accentColor;

  const _VoiceBarsPainter({
    required this.levels,
    required this.primaryColor,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final count = levels.length;
    if (count == 0 || size.width <= 0 || size.height <= 0) return;

    final midY = size.height / 2;
    final slotWidth = size.width / count;
    final barWidth = (slotWidth * 0.46).clamp(2.2, 3.6);
    const minBarHeight = 4.0;
    final maxBarHeight = size.height * 0.86;
    final center = (count - 1) / 2.0;

    final paint = Paint()..style = PaintingStyle.fill;

    for (int i = 0; i < count; i++) {
      final level = levels[i].clamp(0.0, 1.0);
      final h = minBarHeight + (maxBarHeight - minBarHeight) * level;
      final cx = slotWidth * (i + 0.5);
      final distRatio = ((i - center).abs() / center).clamp(0.0, 1.0);

      // 中心以深湖蓝为主，外缘轻柔过渡到暖湖灰/暖陶微韵
      final baseColor =
          Color.lerp(primaryColor, accentColor, distRatio * 0.35)!;
      final alpha = (0.36 + 0.58 * level) * (1.0 - distRatio * 0.25);
      paint.color = baseColor.withValues(alpha: alpha.clamp(0.18, 0.94));

      final rect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, midY),
          width: barWidth,
          height: h,
        ),
        Radius.circular(barWidth / 2),
      );
      canvas.drawRRect(rect, paint);
    }
  }

  @override
  bool shouldRepaint(_VoiceBarsPainter oldDelegate) => true;
}

/// 高定暖纸信笺绘制器：
/// - 横线间距与正文字体行高（29px）精准对齐，文字稳稳落在线上
/// - 极克制的左侧淡暖褐装订边距线
/// - 细腻的纸张微纤维噪点，赋予温润纸页触感
class _JournalPaperPainter extends CustomPainter {
  final double lineHeight;
  final double topPadding;

  const _JournalPaperPainter({
    required this.lineHeight,
    required this.topPadding,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 1. 顶部极细纸页装帧压痕线
    final headerRule = Paint()
      ..color = AppColors.border.withValues(alpha: 0.35)
      ..strokeWidth = 0.7;
    canvas.drawLine(
      const Offset(18, 12),
      Offset(size.width - 18, 12),
      headerRule,
    );

    // 2. 与 TextField 行高严丝合缝的横格信纸线
    final linePaint = Paint()
      ..color = const Color(0xFFC9BFB0).withValues(alpha: 0.32)
      ..strokeWidth = 0.75;

    final firstLineY = topPadding + lineHeight - 1.5;
    for (double y = firstLineY; y < size.height - 16; y += lineHeight) {
      canvas.drawLine(
        Offset(18, y),
        Offset(size.width - 18, y),
        linePaint,
      );
    }

    // 3. 左侧极轻淡暖陶装订参考线（克制不抢眼）
    final marginPaint = Paint()
      ..color = AppColors.accent.withValues(alpha: 0.14)
      ..strokeWidth = 0.8;
    canvas.drawLine(
      const Offset(16, 18),
      Offset(16, size.height - 18),
      marginPaint,
    );

    // 4. 确定性纸纤维微粒，让纯白底产生手工棉纸肌理
    final grainPaint = Paint()
      ..color = const Color(0xFF9C8B74).withValues(alpha: 0.045)
      ..style = PaintingStyle.fill;
    const cell = 36.0;
    int seed = 17;
    for (double y = 14; y < size.height - 14; y += cell) {
      for (double x = 14; x < size.width - 14; x += cell) {
        seed = (seed * 1103515245 + 12345) & 0x7fffffff;
        final ox = ((seed % 100) / 100.0) * (cell - 4);
        seed = (seed * 1103515245 + 12345) & 0x7fffffff;
        final oy = ((seed % 100) / 100.0) * (cell - 4);
        final r = (seed % 3 == 0) ? 0.9 : 0.6;
        canvas.drawCircle(Offset(x + ox, y + oy), r, grainPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _JournalPaperPainter oldDelegate) =>
      oldDelegate.lineHeight != lineHeight ||
      oldDelegate.topPadding != topPadding;
}
