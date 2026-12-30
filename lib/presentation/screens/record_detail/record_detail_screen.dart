/// 记录详情页面（Sarah 2.0 四层拟人化心事回应流）
///
/// 层级结构：
/// - 原始心事引文（含语音回放）
/// - 高危危机分支：Phase 1 情绪危机守门员卡片（隐藏拆解/Pro/追问，提供一键 24h 热线与 30s 呼吸）
/// - 已回应记录（4 层陪伴流）：
///   ① Sarah 的第一句安抚（单屏唯一 Sarah 插画 + 信纸卡片）
///   ② Sarah 帮你理一理（第一人称口语梳理 + 可编辑感受标签 + 默认折叠的四项 NVC 拆解；旧版记录诚实回退展开并支持重读）
///   ③ 想换个角度聊聊吗？（Pro 5 种深度陪伴视角与已生成摘要）
///   ④ 轻量安抚微动作（最多 1–2 轮有边界追问安慰 + 30 秒慢呼吸）
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:mindflow/l10n/app_localizations.dart';
import 'package:mindflow/l10n/journal_copy.dart';
import 'package:mindflow/presentation/widgets/journal_ui.dart';
import 'package:mindflow/presentation/widgets/voice_player.dart';
import '../../../core/di/injection.dart';
import '../../../core/services/ai_auth_service.dart';
import '../../../core/services/deep_analysis_local_service.dart';
import '../../../core/services/pro_subscription_service.dart';
import '../../../core/services/sarah_companion_service.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_typography.dart';
import '../../../domain/entities/deep_analysis_result.dart';
import '../../../domain/entities/nvc_analysis.dart';
import '../../../domain/entities/record.dart';
import '../../bloc/record/record_bloc.dart';
import '../../bloc/record/record_event.dart';
import '../../bloc/record/record_state.dart';
import '../../widgets/ai_auth_dialog.dart';
import '../../widgets/ai_notice.dart';
import '../../widgets/analysis/analysis_widgets.dart';
import '../../widgets/delete_confirmation_dialog.dart';
import '../../widgets/nvc_analyzing_modal.dart';
import '../../widgets/nvc_error_dialog.dart';
import '../../widgets/record_date_time_picker.dart';
import '../../widgets/sarah_avatar.dart';
import '../intervention/deeper_support_screen.dart';
import '../pro/pro_purchase_screen.dart';
import '../settings/settings_screen.dart';
import '../share/share_poster_screen.dart';

class RecordDetailScreen extends StatefulWidget {
  final Record record;

  const RecordDetailScreen({
    super.key,
    required this.record,
  });

  @override
  State<RecordDetailScreen> createState() => _RecordDetailScreenState();
}

class _RecordDetailScreenState extends State<RecordDetailScreen> {
  late List<String> _selectedMoods;
  late DateTime _selectedDateTime;
  NVCAnalysis? _currentNvc;
  bool _isAnalyzing = false;
  bool _isAnalyzingModalVisible = false;
  late bool _nvcDetailsExpanded;

  bool _followUpExpanded = false;
  bool _sendingFollowUp = false;
  String? _pendingFollowUpUserText;
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _followUpController = TextEditingController();
  final FocusNode _followUpFocusNode = FocusNode();
  final List<SarahFollowUpExchange> _followUpExchanges = [];

  final List<DeepAnalysisResult> _deepAnalyses = [];

  bool get _hasProAccess =>
      getIt.isRegistered<ProSubscriptionService>() &&
      getIt<ProSubscriptionService>().hasProFeatureAccess;

  SarahCompanionService get _sarah => SarahCompanionService.resolve();

  @override
  void initState() {
    super.initState();
    _currentNvc = widget.record.nvc;
    final initialMoods = (widget.record.moods != null &&
            widget.record.moods!.isNotEmpty)
        ? widget.record.moods!
        : (_currentNvc?.feelings.map((f) => f.feeling).toList() ?? const []);
    _selectedMoods = _normalizeMoodTags(initialMoods);
    _selectedDateTime = widget.record.createdAt;
    // 旧版历史记录（无 comfort/narrative）默认展开 4 项拆解，绝不伪造假回应；新版默认折叠保持呼吸感
    _nvcDetailsExpanded =
        _currentNvc != null && !_currentNvc!.hasSarahCompanionCopy;
    _followUpFocusNode.addListener(_onFollowUpFocusChanged);
    _followUpController.addListener(_onFollowUpInputChanged);
    _loadSavedDeepAnalysis();
  }

  void _onFollowUpFocusChanged() {
    if (!mounted) return;
    setState(() {});
    if (_followUpFocusNode.hasFocus) {
      _scrollToBottom();
    }
  }

  void _onFollowUpInputChanged() {
    if (mounted) setState(() {});
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: AppMotion.of(context, const Duration(milliseconds: 240)),
        curve: AppMotion.curve,
      );
    });
  }

  @override
  void dispose() {
    _followUpFocusNode.removeListener(_onFollowUpFocusChanged);
    _followUpController.removeListener(_onFollowUpInputChanged);
    _followUpFocusNode.dispose();
    _followUpController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _loadSavedDeepAnalysis() {
    final saved = getIt.isRegistered<DeepAnalysisLocalService>()
        ? getIt<DeepAnalysisLocalService>().getForRecord(widget.record.id)
        : const <DeepAnalysisResult>[];
    final merged = _mergeDeepAnalyses(
      widget.record.deepAnalyses ?? const [],
      saved,
    );
    if (merged.isEmpty) return;
    _deepAnalyses
      ..clear()
      ..addAll(merged);
  }

  List<DeepAnalysisResult> _mergeDeepAnalyses(
    List<DeepAnalysisResult> synced,
    List<DeepAnalysisResult> local,
  ) {
    final byType = <String, DeepAnalysisResult>{
      for (final item in synced) item.type: item,
    };
    for (final item in local) {
      byType[item.type] = item;
    }
    return byType.values.toList(growable: false);
  }

  List<String> _normalizeMoodTags(List<String> source) {
    final seen = <String>{};
    final result = <String>[];

    for (final value in source) {
      final parts = value
          .split(RegExp(r'[，,、；;|/\\\n]+'))
          .map((e) => e.trim())
          .map((e) => e.replaceFirst(RegExp(r'^\d+\s*[.、\-)\]]\s*'), ''))
          .where((e) => e.isNotEmpty);

      for (final part in parts) {
        if (seen.add(part)) {
          result.add(part);
        }
      }
    }

    return result;
  }

  Record _buildDraftRecord({
    DateTime? updatedAt,
    List<String>? moods,
    List<String>? needs,
    NVCAnalysis? nvc,
    ProcessingMode? processingMode,
  }) {
    final effectiveNvc = nvc ?? _currentNvc;
    return widget.record.copyWith(
      createdAt: _selectedDateTime,
      updatedAt: updatedAt ?? widget.record.updatedAt,
      moods: moods ?? _selectedMoods,
      needs: needs ??
          (effectiveNvc != null
              ? effectiveNvc.needs.map((n) => n.need).toList()
              : widget.record.needs),
      nvc: effectiveNvc,
      processingMode: processingMode ??
          (effectiveNvc != null
              ? ProcessingMode.withNVC
              : widget.record.processingMode),
      deepAnalyses: _deepAnalyses.isEmpty
          ? widget.record.deepAnalyses
          : List.unmodifiable(_deepAnalyses),
    );
  }

  Future<void> _pickRecordDateTime() async {
    final pickedDateTime = await showRecordDateTimePicker(
      context: context,
      initialDateTime: _selectedDateTime,
    );

    if (pickedDateTime == null || !mounted) {
      return;
    }

    setState(() {
      _selectedDateTime = pickedDateTime;
    });
  }

  void _editMoodTags() async {
    final result = await showDialog<List<String>>(
      context: context,
      builder: (context) => _TagEditDialog(
        title: JournalCopy.of(context).text("编辑我的感受"),
        initialTags: _selectedMoods,
        suggestions: const [
          '焦虑',
          '开心',
          '平静',
          '愤怒',
          '悲伤',
          '好奇',
          '思考',
          '感激',
          '疲惫',
          '兴奋',
          '不适',
          '愧疚',
          '无奈',
        ],
        iconColor: AppColors.proTextStrong,
        iconBgColor: AppColors.accentLight,
        icon: Icons.favorite,
      ),
    );

    if (result != null && mounted) {
      final normalized = _normalizeMoodTags(result);
      NVCAnalysis? updatedNvc = _currentNvc;
      if (updatedNvc != null) {
        final existingIntensity = {
          for (final f in updatedNvc.feelings) f.feeling: f.intensity,
        };
        updatedNvc = updatedNvc.copyWith(
          feelings: normalized
              .map(
                (tag) => Feeling(
                  feeling: tag,
                  intensity: existingIntensity[tag] ?? IntensityLevel.medium,
                ),
              )
              .toList(),
        );
      }
      setState(() {
        _selectedMoods = normalized;
        _currentNvc = updatedNvc;
      });
    }
  }

  void _triggerNVCAnalysis() {
    setState(() {
      _isAnalyzing = true;
    });

    _showAnalyzingModal(widget.record.transcription);

    context.read<RecordBloc>().add(
          RecordAnalyzeNVC(widget.record.transcription),
        );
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

  void _saveAndClose() {
    final updatedRecord = _buildDraftRecord(
      updatedAt: DateTime.now(),
    );
    context.read<RecordBloc>().add(
          RecordUpdate(
            record: updatedRecord,
            deepAnalyses:
                _deepAnalyses.isEmpty ? null : List.unmodifiable(_deepAnalyses),
          ),
        );
    Navigator.of(context).pop();
  }

  void _deleteRecord() async {
    final confirmed = await DeleteConfirmationDialog.show(context: context);
    if (!mounted || confirmed != true) {
      return;
    }

    context.read<RecordBloc>().add(
          RecordDelete(id: widget.record.id),
        );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(JournalCopy.of(context).text("记录已删除"))),
    );
    Navigator.of(context).pop();
  }

  Future<void> _handleAIAuthRequest(RecordState state) async {
    final result = await AIAuthDialog.show(context: context);
    if (!mounted) {
      return;
    }

    if (result == true) {
      if (getIt.isRegistered<AIAuthService>()) {
        await getIt<AIAuthService>().grant();
      }
      if (!mounted) {
        return;
      }

      final text = (state.transcription?.isNotEmpty ?? false)
          ? state.transcription!
          : widget.record.transcription;
      if (text.isNotEmpty) {
        _showAnalyzingModal(text);
        context.read<RecordBloc>().add(RecordAnalyzeNVC(text));
        setState(() {
          _isAnalyzing = true;
        });
      }
    } else {
      _showAuthDeniedGuidance(context);
    }
  }

  void _showAuthDeniedGuidance(BuildContext context) {
    showJournalSnackBar(
      context,
      JournalCopy.of(context).text("AI功能需要授权才能使用，您可在设置中开启"),
      icon: Icons.info_outline,
      iconColor: AppColors.warning,
      duration: const Duration(seconds: 4),
      action: SnackBarAction(
        label: JournalCopy.of(context).text("去设置"),
        textColor: AppColors.accentWarm,
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const SettingsScreen()),
          );
        },
      ),
    );
  }

  /// 就地将新分析升级为 Sarah 4 层回应并落库，不再弹出冗余的二次确认页
  Future<void> _handleAnalyzedState(RecordState state) async {
    if (state.nvcAnalysis == null) {
      return;
    }

    final languageCode =
        Localizations.maybeLocaleOf(context)?.languageCode ?? 'zh';
    final enriched = await _sarah.enrichFreshAnalysis(
      state.nvcAnalysis!,
      widget.record.transcription,
      languageCode: languageCode,
      now: _selectedDateTime,
    );
    if (!mounted) return;

    final updatedMoods = enriched.feelings.isNotEmpty
        ? _normalizeMoodTags(enriched.feelings.map((f) => f.feeling).toList())
        : _selectedMoods;

    setState(() {
      _currentNvc = enriched;
      _selectedMoods = updatedMoods;
      _nvcDetailsExpanded = false;
    });

    final updatedRecord = _buildDraftRecord(
      nvc: enriched,
      processingMode: ProcessingMode.withNVC,
      moods: updatedMoods,
      needs: enriched.needs.map((n) => n.need).toList(),
      updatedAt: DateTime.now(),
    );
    context.read<RecordBloc>().add(
          RecordUpdate(
            record: updatedRecord,
            deepAnalyses:
                _deepAnalyses.isEmpty ? null : List.unmodifiable(_deepAnalyses),
          ),
        );
  }

  Future<void> _handleAnalyzeErrorState() async {
    final action = await NVCErrorDialog.show(context: context);
    if (!mounted) {
      return;
    }

    if (action == NVCErrorAction.retry) {
      _triggerNVCAnalysis();
    } else if (action == NVCErrorAction.saveText) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _openDeeperSupport(
    DeeperSupportRecommendation recommendation,
  ) async {
    if (!_hasProAccess) {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const ProPurchaseScreen()),
      );
      if (mounted) setState(() {});
      return;
    }

    final result = await Navigator.of(context).push<DeepAnalysisResult>(
      MaterialPageRoute(
        builder: (_) => DeeperSupportScreen(
          analysis: recommendation.toResult(),
          transcription: widget.record.transcription,
        ),
      ),
    );
    if (result != null && mounted) {
      _upsertAndPersistDeepAnalysis(result);
    }
  }

  Future<void> _reviewDeepAnalysis(DeepAnalysisResult analysis) async {
    final result = await Navigator.of(context).push<DeepAnalysisResult>(
      MaterialPageRoute(
        builder: (_) => DeeperSupportScreen(analysis: analysis),
      ),
    );
    if (result != null && mounted) {
      _upsertAndPersistDeepAnalysis(result);
    }
  }

  void _upsertAndPersistDeepAnalysis(DeepAnalysisResult result) {
    setState(() {
      final index =
          _deepAnalyses.indexWhere((item) => item.type == result.type);
      if (index == -1) {
        _deepAnalyses.add(result);
      } else {
        _deepAnalyses[index] = result;
      }
    });
    context.read<RecordBloc>().add(
          RecordUpdate(
            record: _buildDraftRecord(updatedAt: DateTime.now()),
            deepAnalyses: List.unmodifiable(_deepAnalyses),
          ),
        );
  }

  Future<void> _onTapFollowUpButton() async {
    if (_followUpExchanges.isEmpty &&
        !_hasProAccess &&
        !_sarah.canStartFollowUp()) {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const ProPurchaseScreen()),
      );
      if (mounted) setState(() {});
      return;
    }
    AppHaptics.selection();
    final willExpand = !_followUpExpanded;
    setState(() {
      _followUpExpanded = willExpand;
    });
    if (willExpand) {
      _scrollToBottom();
    } else {
      _followUpFocusNode.unfocus();
    }
  }

  Future<void> _submitFollowUp() async {
    final text = _followUpController.text.trim();
    if (text.isEmpty || _sendingFollowUp || _followUpExchanges.length >= 2) {
      return;
    }

    final round = _followUpExchanges.length + 1;
    final languageCode =
        Localizations.maybeLocaleOf(context)?.languageCode ?? 'zh';

    setState(() {
      _sendingFollowUp = true;
      _pendingFollowUpUserText = text;
    });
    _followUpController.clear();
    _scrollToBottom();

    final reply = await _sarah.generateFollowUpReply(
      transcription: widget.record.transcription,
      nvc: _currentNvc,
      userReply: text,
      round: round,
      previousExchange: round == 2 ? _followUpExchanges.single : null,
      languageCode: languageCode,
    );
    if (!mounted) return;

    AppHaptics.light();
    setState(() {
      _sendingFollowUp = false;
      _pendingFollowUpUserText = null;
      _followUpExchanges.add(
        (userText: text, sarahReply: reply),
      );
    });
    if (_followUpExchanges.length >= 2) {
      _followUpFocusNode.unfocus();
    }
    _scrollToBottom();
  }

  Future<void> _openBreathingSheet() async {
    AppHaptics.light();
    await showJournalBottomSheet<void>(
      context: context,
      builder: (_) => const _SarahBreathingSheet(),
    );
  }

  Future<void> _callCrisisHelpline() async {
    final languageCode =
        Localizations.maybeLocaleOf(context)?.languageCode ?? 'zh';
    final uri = Uri.parse(SarahCompanionService.crisisHelplineUri(languageCode));
    try {
      await launchUrl(uri);
    } catch (_) {}
  }

  String _styleLabel(AppLocalizations l10n, SarahResponseStyle style) {
    return switch (style) {
      SarahResponseStyle.warm => l10n.sarahStyleWarmTitle,
      SarahResponseStyle.rational => l10n.sarahStyleRationalTitle,
      SarahResponseStyle.brief => l10n.sarahStyleBriefTitle,
    };
  }

  // ===== Phase 1 危机守门员分支 =====

  List<Widget> _buildCrisisGuardrailSection(
    AppLocalizations l10n,
    NVCAnalysis? nvc,
  ) {
    // 服务端危机保护内容（comfort）优先展示，缺失时回退到内置保护文案，
    // 绝不静默吞掉服务端返回的保护内容。
    final serverProtection = nvc?.comfort?.trim() ?? '';
    return [
      Container(
        key: const ValueKey('sarah-crisis-guardrail-card'),
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.bgCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: AppColors.dangerBorder,
            width: 1.1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const SarahAvatar(
                  pose: SarahPose.hug,
                  size: 56,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.sarahCrisisTitle,
                    style: AppTypography.detailTitle.copyWith(
                      fontSize: 18,
                      color: AppColors.warmInk,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (serverProtection.isNotEmpty) ...[
              Text(
                serverProtection,
                style: AppTypography.detailBody.copyWith(
                  fontSize: 16,
                  color: AppColors.textPrimary,
                  height: 1.68,
                ),
              ),
              const SizedBox(height: 10),
            ],
            Text(
              l10n.sarahCrisisBody,
              style: AppTypography.detailBody.copyWith(
                fontSize: 16,
                color: AppColors.textPrimary,
                height: 1.68,
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: JournalAction(
                l10n.sarahCrisisCallBtn,
                key: const ValueKey('sarah-crisis-call-button'),
                icon: Icons.phone_in_talk_rounded,
                onPressed: _callCrisisHelpline,
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                l10n.sarahCrisisNumberHint,
                textAlign: TextAlign.center,
                style: AppTypography.recordsMeta.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: JournalAction(
                l10n.sarahBreathingAction,
                key: const ValueKey('sarah-breathing-button'),
                icon: Icons.air_rounded,
                secondary: true,
                onPressed: _openBreathingSheet,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      const AiNotice(),
    ];
  }

  // ===== 四层 Sarah 回应流 =====

  List<Widget> _buildSarahResponseStream(
    AppLocalizations l10n,
    NVCAnalysis nvc,
  ) {
    final isLegacy = !nvc.hasSarahCompanionCopy;

    return [
      if (isLegacy)
        _buildLegacyRereadBanner(l10n)
      else ...[
        if (nvc.comfort != null && nvc.comfort!.trim().isNotEmpty) ...[
          _buildLayer1ComfortCard(l10n, nvc),
          const SizedBox(height: AppSpacing.lg),
        ],
      ],
      _buildLayer2NarrativeAndBreakdown(l10n, nvc, isLegacy: isLegacy),
      const SizedBox(height: AppSpacing.xl),
      _buildLayer3Perspectives(l10n, nvc),
      const SizedBox(height: AppSpacing.lg),
      _buildLayer4LightComfortActions(l10n, nvc),
      const SizedBox(height: AppSpacing.md),
      const AiNotice(),
    ];
  }

  /// 旧版纯结构化分析记录的诚实过渡横幅（唯一 SarahAvatar 落在横幅）
  Widget _buildLegacyRereadBanner(AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Container(
        key: const ValueKey('sarah-legacy-reread-banner'),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.bgCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Row(
          children: [
            const SarahAvatar(
              pose: SarahPose.reading,
              size: 44,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.sarahLegacyBannerText,
                    style: AppTypography.recordsMeta.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  GestureDetector(
                    onTap: _isAnalyzing ? null : _triggerNVCAnalysis,
                    child: Text(
                      l10n.sarahLegacyRereadAction,
                      style: AppTypography.bodySecondary.copyWith(
                        fontSize: 14,
                        color: AppColors.primaryDark,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: _isAnalyzing ? null : _triggerNVCAnalysis,
              icon: const Icon(
                Icons.refresh_rounded,
                size: 20,
                color: AppColors.primary,
              ),
              tooltip: l10n.sarahLegacyRereadAction,
            ),
          ],
        ),
      ),
    );
  }

  /// Layer ①：Sarah 的第一句安抚（本屏唯一的 Sarah 插画）
  Widget _buildLayer1ComfortCard(AppLocalizations l10n, NVCAnalysis nvc) {
    final isPositive = SarahCompanionService.isPositiveAnalysis(
      nvc,
      widget.record.transcription,
    );
    final pose = SarahPose.forComfort(
      timestamp: _selectedDateTime,
      isPositive: isPositive,
      textHint:
          '${widget.record.transcription} ${nvc.feelings.map((f) => f.feeling).join(' ')}',
    );

    return Column(
      key: const ValueKey('sarah-layer-comfort'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SarahAvatar(
              pose: pose,
              size: 52,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.sarahLayerComfortTitle,
                    style: AppTypography.sectionTitle.copyWith(
                      color: AppColors.warmInk,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.accentWarm,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      _styleLabel(l10n, _sarah.responseStyle),
                      style: AppTypography.recordsMeta.copyWith(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: AppColors.bgCard,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.borderLight, width: 0.9),
          ),
          clipBehavior: Clip.antiAlias,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: 4,
                  color: AppColors.accent,
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 18, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          nvc.comfort!.trim(),
                          style: AppTypography.bodyPrimary.copyWith(
                            fontSize: 16,
                            height: 1.72,
                            color: AppColors.warmInk,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            l10n.sarahDailyNoteSignature,
                            style: AppTypography.recordsMeta.copyWith(
                              color: AppColors.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Layer ②：Sarah 帮你理一理（口语化叙述 + 可编辑感受胶囊 + 折叠四项拆解）
  Widget _buildLayer2NarrativeAndBreakdown(
    AppLocalizations l10n,
    NVCAnalysis nvc, {
    required bool isLegacy,
  }) {
    final narrative = nvc.narrative?.trim() ?? '';
    final displayFeelings = _selectedMoods.isNotEmpty
        ? _selectedMoods
        : nvc.feelings.map((f) => f.feeling).toList();

    return Container(
      key: const ValueKey('sarah-layer-narrative'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderLight, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.sarahLayerNarrativeTitle,
                  style: AppTypography.sectionTitle.copyWith(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                  ),
                ),
              ),
              InkWell(
                onTap: _editMoodTags,
                borderRadius: BorderRadius.circular(999),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.edit_outlined,
                        size: 15,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        l10n.newFeeling,
                        style: AppTypography.recordsMeta.copyWith(
                          color: AppColors.primaryDark,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (displayFeelings.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: displayFeelings
                  .map(
                    (tag) => GestureDetector(
                      onTap: _editMoodTags,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.accentLight,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: AppColors.accent.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          JournalCopy.of(context).text(tag),
                          style: AppTypography.tagLabel.copyWith(
                            fontSize: 12,
                            color: AppColors.proTextStrong,
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
          if (narrative.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              narrative,
              style: AppTypography.detailBody.copyWith(
                fontSize: 16,
                height: 1.68,
                color: AppColors.textPrimary,
              ),
            ),
          ],
          const SizedBox(height: 12),
          InkWell(
            key: const ValueKey('sarah-toggle-nvc-details'),
            onTap: () {
              AppHaptics.selection();
              setState(() {
                _nvcDetailsExpanded = !_nvcDetailsExpanded;
              });
            },
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.bgCardSecondary,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.layers_outlined,
                    size: 16,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _nvcDetailsExpanded
                          ? l10n.sarahCollapseNvcDetails
                          : l10n.sarahExpandNvcDetails,
                      style: AppTypography.bodySecondary.copyWith(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(
                    _nvcDetailsExpanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 20,
                    color: AppColors.textMuted,
                  ),
                ],
              ),
            ),
          ),
          if (_nvcDetailsExpanded) ...[
            const SizedBox(height: AppSpacing.md),
            ..._buildBasicTabCards(nvc),
          ],
        ],
      ),
    );
  }

  /// 四项结构化 NVC 卡片（在抽屉展开或旧版记录回退态下展示）
  List<Widget> _buildBasicTabCards(NVCAnalysis nvc) {
    final l10n = AppLocalizations.resolve(context);
    final insight = nvc.request ??
        nvc.insight ??
        JournalCopy.of(context).text("尝试在双方情绪平稳时，以“我”开头表达感受，而非指责。");
    return [
      NVCInfoCard(
        icon: Icons.remove_red_eye_outlined,
        iconColor: AppColors.primary,
        iconBgColor: AppColors.navPill,
        title: l10n.observationTitle,
        content: Text(nvc.observation, style: AppTypography.detailBody),
      ),
      const SizedBox(height: AppSpacing.md),
      NVCInfoCard(
        icon: Icons.favorite,
        iconColor: AppColors.proTextStrong,
        iconBgColor: AppColors.accentLight,
        title: l10n.feelingsTitle,
        onEdit: _editMoodTags,
        content: Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: nvc.feelings
              .map(
                (f) => Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border, width: 1),
                  ),
                  child: Text(f.feeling, style: AppTypography.tagLabel),
                ),
              )
              .toList(),
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      NVCInfoCard(
        icon: Icons.spa_outlined,
        iconColor: AppColors.primary,
        iconBgColor: AppColors.navPill,
        title: l10n.needsTitle,
        content: Text(
          nvc.needs.map((n) => n.need).join('、'),
          style: AppTypography.detailBody,
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      NVCInfoCard(
        icon: Icons.lightbulb_outline,
        iconColor: AppColors.proTextStrong,
        iconBgColor: AppColors.accentLight,
        title: l10n.actionIdeas,
        content: NVCActionTipsContent(
          text: insight,
          style: AppTypography.detailBody,
        ),
      ),
    ];
  }

  /// Layer ③：想换个角度聊聊吗？（Pro 5 种深度陪伴视角与已生成摘要）
  Widget _buildLayer3Perspectives(AppLocalizations l10n, NVCAnalysis nvc) {
    final hasProAccess = _hasProAccess;
    final recommendations = buildDeeperSupportRecommendations(
      copy: JournalCopy.of(context),
      transcription: widget.record.transcription,
      analysis: nvc,
    );
    final recommendedType = recommendedDeeperSupportType(
      transcription: widget.record.transcription,
      analysis: nvc,
    );
    final generatedTypes = _deepAnalyses.map((item) => item.type).toSet();
    final available = recommendations
        .where((item) => !generatedTypes.contains(item.type.name))
        .toList();
    final ordered = [
      ...available.where((item) => item.type == recommendedType),
      ...available.where((item) => item.type != recommendedType),
    ];

    return Column(
      key: const ValueKey('sarah-layer-perspectives'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                l10n.sarahLayerPerspectivesTitle,
                style: AppTypography.sectionTitle.copyWith(
                  color: AppColors.warmInk,
                  fontSize: 16,
                ),
              ),
            ),
            const SizedBox(width: 8),
            const JournalProBadge(),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          l10n.sarahLayerPerspectivesSubtitle,
          style: AppTypography.sectionSubtle,
        ),
        const SizedBox(height: 12),
        if (_deepAnalyses.isNotEmpty) ...[
          ..._deepAnalyses.map(
            (analysis) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: DeepAnalysisSummaryCard(
                analysis: analysis,
                onTap: () => _reviewDeepAnalysis(analysis),
              ),
            ),
          ),
        ],
        ...ordered.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: AnalysisMethodRow(
              recommendation: item,
              isRecommended: item.type == recommendedType,
              hasProAccess: hasProAccess,
              onTap: () => _openDeeperSupport(item),
            ),
          ),
        ),
      ],
    );
  }

  /// Layer ④：轻量安抚微动作（1–2 轮有边界追问 + 30 秒慢呼吸）
  Widget _buildLayer4LightComfortActions(
    AppLocalizations l10n,
    NVCAnalysis nvc,
  ) {
    final remainingFree = _sarah.remainingFreeFollowUpsToday();
    final showQuotaHint = !_hasProAccess && _followUpExchanges.isEmpty;

    return Column(
      key: const ValueKey('sarah-layer-light-actions'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final followUpBtn = OutlinedButton.icon(
              key: const ValueKey('sarah-followup-toggle-button'),
              onPressed: _onTapFollowUpButton,
              style: OutlinedButton.styleFrom(
                backgroundColor:
                    _followUpExpanded ? AppColors.navPill : AppColors.bgCard,
                foregroundColor: AppColors.primaryDark,
                minimumSize: const Size(48, 46),
                side: BorderSide(
                  color: _followUpExpanded
                      ? AppColors.primary.withValues(alpha: 0.45)
                      : AppColors.borderLight,
                ),
                shape: const StadiumBorder(),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              ),
              icon: const Icon(Icons.chat_bubble_outline_rounded, size: 17),
              label: Text(
                l10n.sarahFollowUpAction,
                style: AppTypography.buttonMedium.copyWith(
                  fontSize: 14,
                  color: AppColors.primaryDark,
                ),
              ),
            );

            final breathBtn = OutlinedButton.icon(
              key: const ValueKey('sarah-breathing-button'),
              onPressed: _openBreathingSheet,
              style: OutlinedButton.styleFrom(
                backgroundColor: AppColors.bgCard,
                foregroundColor: AppColors.primaryDark,
                minimumSize: const Size(48, 46),
                side: const BorderSide(color: AppColors.borderLight),
                shape: const StadiumBorder(),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              ),
              icon: const Icon(Icons.air_rounded, size: 17),
              label: Text(
                l10n.sarahBreathingAction,
                style: AppTypography.buttonMedium.copyWith(
                  fontSize: 14,
                  color: AppColors.primaryDark,
                ),
              ),
            );

            if (constraints.maxWidth < 340) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  followUpBtn,
                  const SizedBox(height: 8),
                  breathBtn,
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: followUpBtn),
                const SizedBox(width: 8),
                Expanded(child: breathBtn),
              ],
            );
          },
        ),
        if (showQuotaHint) ...[
          const SizedBox(height: 6),
          Text(
            l10n.sarahFollowUpFreeQuota(remainingFree),
            style: AppTypography.recordsMeta.copyWith(
              color: AppColors.textMuted,
              fontSize: 12,
            ),
          ),
        ],
        if (_followUpExpanded) ...[
          const SizedBox(height: 12),
          _buildFollowUpPanel(l10n),
        ],
      ],
    );
  }

  Widget _buildFollowUpPanel(AppLocalizations l10n) {
    final completedRounds = _followUpExchanges.length >= 2;
    final hasInput = _followUpController.text.trim().isNotEmpty;
    final isFocused = _followUpFocusNode.hasFocus;
    final copy = JournalCopy.of(context);
    final quickPrompts = [
      copy.text('其实我最在意的是…'),
      copy.text('我只是想有人听我说'),
      copy.text('我该怎么开口比较好'),
    ];
    final currentRound = (_followUpExchanges.length + 1).clamp(1, 2);

    return Container(
      key: const ValueKey('sarah-followup-panel'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderLight, width: 0.9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 顶部极简状态头：轮次指示 + 轻巧收起
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(
                  color: AppColors.accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  completedRounds
                      ? l10n.sarahFollowUpAction
                      : '${l10n.sarahFollowUpAction} · $currentRound/2',
                  style: AppTypography.recordsMeta.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              InkWell(
                onTap: () {
                  _followUpFocusNode.unfocus();
                  setState(() => _followUpExpanded = false);
                },
                borderRadius: BorderRadius.circular(999),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(
                    Icons.keyboard_arrow_up_rounded,
                    size: 18,
                    color: AppColors.textTertiary,
                  ),
                ),
              ),
            ],
          ),
          if (_followUpExchanges.isEmpty &&
              _pendingFollowUpUserText == null) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: quickPrompts
                  .map(
                    (prompt) => GestureDetector(
                      onTap: () {
                        AppHaptics.selection();
                        _followUpController.text = prompt;
                        _followUpController.selection =
                            TextSelection.collapsed(offset: prompt.length);
                        _followUpFocusNode.requestFocus();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.bgCardSecondary,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: AppColors.borderLight,
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          prompt,
                          style: AppTypography.tagLabel.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
          for (int i = 0; i < _followUpExchanges.length; i++) ...[
            const SizedBox(height: 12),
            _buildUserFollowUpBubble(_followUpExchanges[i].userText),
            const SizedBox(height: 10),
            _buildSarahFollowUpBubble(_followUpExchanges[i].sarahReply),
          ],
          if (_pendingFollowUpUserText != null) ...[
            const SizedBox(height: 12),
            _buildUserFollowUpBubble(_pendingFollowUpUserText!),
          ],
          if (_sendingFollowUp) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.bgPrimary,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.borderLight, width: 0.8),
              ),
              child: Row(
                children: [
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l10n.sarahReadingTitle,
                      style: AppTypography.recordsMeta.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (!completedRounds) ...[
            const SizedBox(height: 14),
            AnimatedContainer(
              duration:
                  AppMotion.of(context, const Duration(milliseconds: 180)),
              curve: AppMotion.curve,
              decoration: BoxDecoration(
                color: AppColors.bgPrimary,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: isFocused
                      ? AppColors.primary.withValues(alpha: 0.55)
                      : AppColors.border,
                  width: isFocused ? 1.2 : 0.9,
                ),
              ),
              padding: const EdgeInsets.fromLTRB(16, 4, 6, 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      key: const ValueKey('sarah-followup-input'),
                      controller: _followUpController,
                      focusNode: _followUpFocusNode,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      scrollPadding: const EdgeInsets.only(bottom: 120),
                      style: AppTypography.bodySecondary.copyWith(
                        fontSize: 14,
                        height: 1.5,
                        color: AppColors.warmInk,
                      ),
                      decoration: InputDecoration(
                        filled: false,
                        fillColor: Colors.transparent,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 10,
                        ),
                        isDense: true,
                        hintText: l10n.sarahFollowUpHint,
                        hintStyle: AppTypography.bodySecondary.copyWith(
                          fontSize: 14,
                          color: AppColors.textTertiary,
                        ),
                      ),
                      onSubmitted: (_) => _submitFollowUp(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Tooltip(
                      message: l10n.sarahFollowUpSend,
                      child: Material(
                        key: const ValueKey('sarah-followup-send-button'),
                        color: _sendingFollowUp
                            ? AppColors.primary.withValues(alpha: 0.7)
                            : hasInput
                                ? AppColors.primary
                                : AppColors.borderLight,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: _sendingFollowUp ? null : _submitFollowUp,
                          child: SizedBox(
                            width: 36,
                            height: 36,
                            child: Center(
                              child: _sendingFollowUp
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Icon(
                                      Icons.arrow_upward_rounded,
                                      size: 20,
                                      color: hasInput
                                          ? Colors.white
                                          : AppColors.textTertiary,
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.bgCardSecondary,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                l10n.sarahFollowUpRoundDone,
                textAlign: TextAlign.center,
                style: AppTypography.recordsMeta.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildUserFollowUpBubble(String text) {
    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 280),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: const BoxDecoration(
            color: AppColors.navPill,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
              bottomLeft: Radius.circular(16),
              bottomRight: Radius.circular(4),
            ),
          ),
          child: Text(
            text,
            style: AppTypography.bodySecondary.copyWith(
              fontSize: 14,
              height: 1.55,
              color: AppColors.warmInk,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSarahFollowUpBubble(String text) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.bgPrimary,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.borderLight,
          width: 0.8,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 3, color: AppColors.accent),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(13, 12, 14, 12),
                child: Text(
                  text,
                  style: AppTypography.detailBody.copyWith(
                    fontSize: 16,
                    height: 1.65,
                    color: AppColors.warmInk,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 未分析纯文本记录：温柔邀请 Sarah 回应 + 保留感受标签入口
  List<Widget> _buildUnanalyzedSection(AppLocalizations l10n) {
    return [
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.bgCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.borderLight, width: 0.9),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const SarahAvatar(
                  pose: SarahPose.smile,
                  size: 48,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.sarahAskResponseTitle,
                    style: AppTypography.sectionTitle.copyWith(
                      color: AppColors.warmInk,
                      fontSize: 16,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            JournalAction(
              l10n.sarahRespondButton,
              key: const ValueKey('record-detail-ask-sarah-button'),
              icon: Icons.auto_awesome_outlined,
              onPressed: _isAnalyzing ? null : _triggerNVCAnalysis,
            ),
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      JournalGroup(
        children: [
          JournalRow(
            icon: Icons.favorite_border_rounded,
            emphasized: true,
            title: _selectedMoods.isEmpty
                ? l10n.newFeeling
                : _selectedMoods.map(JournalCopy.of(context).text).join('、'),
            onTap: _editMoodTags,
            trailing: const Icon(
              Icons.edit_outlined,
              size: 19,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.resolve(context);
    final nvc = _currentNvc;
    final isCrisis = SarahCompanionService.isHighRiskCrisis(
      widget.record.transcription,
      nvc: nvc,
    );
    final dateText = formatRecordDateTime(
      _selectedDateTime,
      languageCode: Localizations.maybeLocaleOf(context)?.languageCode ?? 'zh',
    );
    final width = MediaQuery.sizeOf(context).width;
    final measure = TextPainter(
      text: TextSpan(text: dateText, style: AppTypography.appBarTitle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final separateDate = measure.width + 30 > width - 164;
    measure.layout(maxWidth: width - 30);
    final dateHeight =
        (measure.height + 16).clamp(44.0, double.infinity).toDouble();
    measure.dispose();

    final dateButton = GestureDetector(
      onTap: _pickRecordDateTime,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                dateText,
                maxLines: 4,
                textAlign: TextAlign.center,
                style: AppTypography.appBarTitle.copyWith(fontSize: 16),
              ),
            ),
            const SizedBox(width: 2),
            const Icon(
              Icons.expand_more_rounded,
              size: 18,
              color: AppColors.primaryDark,
            ),
          ],
        ),
      ),
    );

    return BlocListener<RecordBloc, RecordState>(
      listener: (context, state) {
        if (state.status == RecordStatus.needsAIAuth && _isAnalyzing) {
          _hideAnalyzingModal();
          setState(() {
            _isAnalyzing = false;
          });

          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (ModalRoute.of(context)?.isCurrent ?? false) {
              _handleAIAuthRequest(state);
            }
          });
        } else if (state.status == RecordStatus.analyzed && _isAnalyzing) {
          _hideAnalyzingModal();
          setState(() {
            _isAnalyzing = false;
          });

          _handleAnalyzedState(state);
        } else if (state.status == RecordStatus.error && _isAnalyzing) {
          _hideAnalyzingModal();
          setState(() {
            _isAnalyzing = false;
          });

          _handleAnalyzeErrorState();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.bgPrimary,
        appBar: AppBar(
          titleSpacing: 0,
          backgroundColor: AppColors.bgPrimary,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          foregroundColor: AppColors.primaryDark,
          title: separateDate ? null : dateButton,
          bottom: separateDate
              ? PreferredSize(
                  preferredSize: Size.fromHeight(dateHeight),
                  child: SizedBox(
                    height: dateHeight,
                    width: double.infinity,
                    child: Center(child: dateButton),
                  ),
                )
              : null,
          centerTitle: true,
          actions: [
            IconButton(
              onPressed: () => SharePosterScreen.show(
                context: context,
                record: _buildDraftRecord(),
              ),
              icon: const Icon(
                Icons.share_outlined,
                size: 22,
                color: AppColors.primary,
              ),
              tooltip: l10n.exportActionShare,
            ),
            const SizedBox(width: 4),
            IconButton(
              onPressed: _deleteRecord,
              icon: const Icon(
                Icons.delete_outline,
                size: 22,
                color: AppColors.danger,
              ),
              tooltip: l10n.actionDelete,
            ),
          ],
        ),
        bottomNavigationBar: MediaQuery.viewInsetsOf(context).bottom > 0
            ? null
            : Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: AppColors.bgPrimary,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, -2),
                    ),
                  ],
                ),
                child: SafeArea(
                  top: false,
                  child: SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      key: const ValueKey('record-detail-done-button'),
                      onPressed: _saveAndClose,
                      style: TextButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        padding:
                            const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28),
                        ),
                      ),
                      child: Text(
                        l10n.actionDone,
                        style: AppTypography.buttonLarge,
                      ),
                    ),
                  ),
                ),
              ),
        body: SingleChildScrollView(
          controller: _scrollController,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(AppSpacing.pageHorizontal),
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.record.audioUrl?.isNotEmpty == true)
                VoicePlayer(path: widget.record.audioUrl!),
              Padding(
                padding: const EdgeInsets.only(left: 2, bottom: 8),
                child: Text(
                  l10n.sarahOriginalNoteTitle,
                  style: AppTypography.recordsMeta.copyWith(
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TranscriptionQuote(text: widget.record.transcription),
              const SizedBox(height: AppSpacing.lg),
              if (isCrisis)
                ..._buildCrisisGuardrailSection(l10n, nvc)
              else if (nvc != null)
                ..._buildSarahResponseStream(l10n, nvc)
              else ...[
                ..._buildUnanalyzedSection(l10n),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 30 秒慢呼吸陪伴面板（4s 吸气 - 2s 停顿 - 6s 呼气）
class _SarahBreathingSheet extends StatefulWidget {
  const _SarahBreathingSheet();

  @override
  State<_SarahBreathingSheet> createState() => _SarahBreathingSheetState();
}

class _SarahBreathingSheetState extends State<_SarahBreathingSheet> {
  static const int _totalSeconds = 30;
  int _elapsedSeconds = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_elapsedSeconds + 1 >= _totalSeconds) {
        setState(() {
          _elapsedSeconds = _totalSeconds;
        });
        timer.cancel();
      } else {
        setState(() {
          _elapsedSeconds += 1;
        });
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.resolve(context);
    final reduced = AppMotion.reduced(context);
    final isDone = _elapsedSeconds >= _totalSeconds;
    final cycleSecond = _elapsedSeconds % 12;

    late final String phaseText;
    late final double targetScale;
    if (isDone) {
      phaseText = l10n.sarahBreathingDone;
      targetScale = 1.0;
    } else if (cycleSecond < 4) {
      phaseText = l10n.sarahBreathingInhale;
      targetScale = 1.18;
    } else if (cycleSecond < 6) {
      phaseText = l10n.sarahBreathingHold;
      targetScale = 1.18;
    } else {
      phaseText = l10n.sarahBreathingExhale;
      targetScale = 0.88;
    }

    final remaining = (_totalSeconds - _elapsedSeconds).clamp(0, _totalSeconds);

    return JournalSheetSurface(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.sarahBreathingTitle,
            style: AppTypography.modalTitle,
          ),
          const SizedBox(height: 14),
          const SarahAvatar(
            pose: SarahPose.breathing,
            size: 68,
            animate: true,
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: 168,
            height: 168,
            child: Center(
              child: AnimatedScale(
                scale: reduced ? 1.0 : targetScale,
                duration: reduced
                    ? Duration.zero
                    : const Duration(milliseconds: 950),
                curve: Curves.easeInOut,
                child: Container(
                  width: 132,
                  height: 132,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.primary.withValues(alpha: 0.13),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.42),
                      width: 1.6,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    isDone ? '✓' : '${remaining}s',
                    style: AppTypography.pageTitle.copyWith(
                      fontSize: 22,
                      color: AppColors.primaryDark,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            phaseText,
            textAlign: TextAlign.center,
            style: AppTypography.bodyPrimary.copyWith(
              fontSize: 16,
              color: AppColors.warmInk,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: JournalAction(
              l10n.actionDone,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      ),
    );
  }
}

class _TagEditDialog extends StatefulWidget {
  final String title;
  final List<String> initialTags;
  final List<String> suggestions;
  final Color iconColor;
  final Color iconBgColor;
  final IconData icon;

  const _TagEditDialog({
    required this.title,
    required this.initialTags,
    required this.suggestions,
    required this.iconColor,
    required this.iconBgColor,
    required this.icon,
  });

  @override
  State<_TagEditDialog> createState() => _TagEditDialogState();
}

class _TagEditDialogState extends State<_TagEditDialog> {
  late List<String> _selectedTags;
  final TextEditingController _customTagController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selectedTags = List.from(widget.initialTags);
  }

  @override
  void dispose() {
    _customTagController.dispose();
    super.dispose();
  }

  void _toggleTag(String tag) {
    setState(() {
      if (_selectedTags.contains(tag)) {
        _selectedTags.remove(tag);
      } else {
        _selectedTags.add(tag);
      }
    });
  }

  void _addCustomTag() {
    final customTag = _customTagController.text.trim();
    if (customTag.isNotEmpty && !_selectedTags.contains(customTag)) {
      setState(() {
        _selectedTags.add(customTag);
        _customTagController.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadiusLg),
      ),
      child: Container(
        constraints: const BoxConstraints(maxHeight: 600),
        padding: const EdgeInsets.all(AppSpacing.xl),
        decoration: BoxDecoration(
          color: AppColors.bgPrimary,
          borderRadius: BorderRadius.circular(AppSpacing.cardRadiusLg),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: widget.iconBgColor,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(widget.icon, size: 18, color: widget.iconColor),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    widget.title,
                    style: AppTypography.detailTitle,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            if (_selectedTags.isNotEmpty) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.bgCard,
                  borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
                ),
                child: Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: _selectedTags.map((tag) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: widget.iconBgColor,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            JournalCopy.of(context).text(tag),
                            style: AppTypography.tagLabel.copyWith(
                              color: widget.iconColor,
                            ),
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: () => _toggleTag(tag),
                            child: Icon(
                              Icons.close,
                              size: 16,
                              color: widget.iconColor,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      JournalCopy.of(context).text("建议标签"),
                      style: AppTypography.modalCaption.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: widget.suggestions.map((tag) {
                        final isSelected = _selectedTags.contains(tag);
                        return GestureDetector(
                          onTap: () => _toggleTag(tag),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? widget.iconBgColor
                                  : AppColors.bgCard,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isSelected
                                    ? widget.iconColor
                                    : AppColors.border,
                                width: 1,
                              ),
                            ),
                            child: Text(
                              JournalCopy.of(context).text(tag),
                              style: AppTypography.tagLabel.copyWith(
                                color: isSelected
                                    ? widget.iconColor
                                    : AppColors.textSecondary,
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                JournalCopy.of(context).text("自定义标签"),
                style: AppTypography.modalCaption.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Container(
              decoration: BoxDecoration(
                color: AppColors.bgCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.borderLight,
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.02),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _customTagController,
                      style: AppTypography.buttonMedium,
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        hintText: JournalCopy.of(context).text("输入并添加..."),
                        hintStyle: AppTypography.bodySecondary.copyWith(
                          color: AppColors.textSubtle,
                        ),
                      ),
                      onSubmitted: (_) => _addCustomTag(),
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.only(right: 8),
                    child: Material(
                      color: widget.iconBgColor,
                      borderRadius:
                          BorderRadius.circular(AppSpacing.cardRadius),
                      child: InkWell(
                        onTap: _addCustomTag,
                        borderRadius:
                            BorderRadius.circular(AppSpacing.cardRadius),
                        child: Container(
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          child: Icon(
                            Icons.add,
                            color: widget.iconColor,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    style: TextButton.styleFrom(
                      backgroundColor: AppColors.bgCard,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(AppSpacing.cardRadius),
                      ),
                    ),
                    child: Text(
                      AppLocalizations.resolve(context).cancel,
                      style: AppTypography.buttonMedium.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context, _selectedTags),
                    style: TextButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(AppSpacing.cardRadius),
                      ),
                    ),
                    child: Text(
                      AppLocalizations.resolve(context).actionDone,
                      style: AppTypography.buttonMedium.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
