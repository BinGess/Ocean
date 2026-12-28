/// 记录详情页面
/// 用于查看和编辑单条记录，支持添加标签和触发NVC分析
library;

import 'package:mindflow/l10n/journal_copy.dart';
import 'package:mindflow/l10n/app_localizations.dart';
import 'package:mindflow/presentation/widgets/journal_ui.dart';
import 'package:mindflow/presentation/screens/records/local_history.dart';
import 'package:mindflow/presentation/widgets/voice_player.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../domain/entities/record.dart';
import '../../../domain/entities/nvc_analysis.dart';
import '../../../domain/entities/deep_analysis_result.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_typography.dart';
import '../../bloc/record/record_bloc.dart';
import '../../bloc/record/record_event.dart';
import '../../bloc/record/record_state.dart';
import '../../widgets/nvc_confirmation_modal.dart';
import '../../widgets/nvc_error_dialog.dart';
import '../../widgets/delete_confirmation_dialog.dart';
import '../../widgets/ai_auth_dialog.dart';
import '../../widgets/record_date_time_picker.dart';
import '../../widgets/nvc_analyzing_modal.dart';
import '../../widgets/ai_notice.dart';
import '../../widgets/analysis/analysis_widgets.dart';
import '../../../core/di/injection.dart';
import '../../../core/services/ai_auth_service.dart';
import '../../../core/services/deep_analysis_local_service.dart';
import '../../../core/services/pro_subscription_service.dart';
import '../intervention/deeper_support_screen.dart';
import '../pro/pro_purchase_screen.dart';
import '../share/share_poster_screen.dart';
import '../settings/settings_screen.dart';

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
  bool _isAnalyzing = false;
  bool _isAnalyzingModalVisible = false;

  /// 分析 Tab：0 = 基础分析，1 = 专业分析。
  int _activeAnalysisTab = 0;
  final List<DeepAnalysisResult> _deepAnalyses = [];

  bool get _hasProAccess =>
      getIt.isRegistered<ProSubscriptionService>() &&
      getIt<ProSubscriptionService>().hasProFeatureAccess;

  @override
  void initState() {
    super.initState();
    _selectedMoods = _normalizeMoodTags(widget.record.moods ?? const []);
    _selectedDateTime = widget.record.createdAt;
    _loadSavedDeepAnalysis();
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
    return widget.record.copyWith(
      createdAt: _selectedDateTime,
      updatedAt: updatedAt ?? widget.record.updatedAt,
      moods: moods ?? _selectedMoods,
      needs: needs ?? widget.record.needs,
      nvc: nvc ?? widget.record.nvc,
      processingMode: processingMode ?? widget.record.processingMode,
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

  /// 打开标签编辑对话框（和NVC一样）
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
          '无奈'
        ],
        iconColor: const Color(0xFFA35C2A),
        iconBgColor: const Color(0xFFFAEDDB),
        icon: Icons.favorite,
      ),
    );

    if (result != null) {
      setState(() {
        _selectedMoods = _normalizeMoodTags(result);
      });
      // TODO: 保存到数据库
    }
  }

  /// 触发NVC分析
  void _triggerNVCAnalysis() {
    setState(() {
      _isAnalyzing = true;
    });

    _showAnalyzingModal(widget.record.transcription);

    // 发送NVC分析请求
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

  /// 保存并关闭
  void _saveAndClose() {
    final updatedRecord = _buildDraftRecord(
      updatedAt: DateTime.now(),
    );
    context.read<RecordBloc>().add(RecordUpdate(record: updatedRecord));
    Navigator.of(context).pop();
  }

  /// 删除记录
  void _deleteRecord() async {
    final confirmed = await DeleteConfirmationDialog.show(context: context);
    if (!mounted || confirmed != true) {
      return;
    }

    // 删除记录
    context.read<RecordBloc>().add(
          RecordDelete(id: widget.record.id),
        );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(JournalCopy.of(context).text("记录已删除"))),
    );
    Navigator.of(context).pop(); // 关闭详情页
  }

  /// 处理AI授权请求
  Future<void> _handleAIAuthRequest(RecordState state) async {
    final result = await AIAuthDialog.show(context: context);
    if (!mounted) {
      return;
    }

    if (result == true) {
      // 用户同意授权
      await getIt<AIAuthService>().grant();
      if (!mounted) {
        return;
      }

      // 重新触发NVC分析
      if (state.transcription != null && state.transcription!.isNotEmpty) {
        _showAnalyzingModal(state.transcription!);
        context.read<RecordBloc>().add(
              RecordAnalyzeNVC(state.transcription!),
            );
        setState(() {
          _isAnalyzing = true;
        });
      }
    } else {
      // 用户拒绝授权
      _showAuthDeniedGuidance(context);
    }
  }

  /// 显示拒绝授权引导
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

  Future<void> _handleAnalyzedState(RecordState state) async {
    if (state.nvcAnalysis == null) {
      return;
    }

    final result = await NVCConfirmationModal.show(
      context: context,
      initialAnalysis: state.nvcAnalysis!,
      transcription: widget.record.transcription,
      record: _buildDraftRecord(),
      onRevert: () {
        // 还原为仅记录
      },
    );

    if (!mounted) {
      return;
    }

    if (result?.action == NVCModalAction.confirm) {
      final analysis = result?.analysis;
      if (analysis != null) {
        final selectedDateTime = result?.selectedDateTime;
        if (selectedDateTime != null) {
          setState(() {
            _selectedDateTime = selectedDateTime;
          });
        }
        final updatedRecord = _buildDraftRecord(
          nvc: analysis,
          processingMode: ProcessingMode.withNVC,
          moods: analysis.feelings.map((f) => f.feeling).toList(),
          needs: analysis.needs.map((n) => n.need).toList(),
          updatedAt: DateTime.now(),
        );
        context.read<RecordBloc>().add(
              RecordUpdate(
                record: updatedRecord,
                deepAnalyses: result?.deepAnalyses,
              ),
            );
      }
      Navigator.of(context).pop();
      return;
    }

    if (result?.action == NVCModalAction.delete) {
      context.read<RecordBloc>().add(
            RecordDelete(id: widget.record.id),
          );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(JournalCopy.of(context).text("记录已删除"))),
      );
      Navigator.of(context).pop();
    }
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

  /// 进入某个深入分析方法（Pro 校验在内）。
  Future<void> _openDeeperSupport(
    DeeperSupportRecommendation recommendation,
  ) async {
    if (!_hasProAccess) {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const ProPurchaseScreen()),
      );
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

  /// 回看已生成的深入分析结果。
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

  /// 写入/更新一条深入分析，并随记录一起持久化（与确认页同一条路径）。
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

  /// 已分析记录：基础 / 专业 分 Tab 常驻展示。
  List<Widget> _buildAnalysisSection(NVCAnalysis nvc) {
    return [
      AnalysisTabBar(
        activeIndex: _activeAnalysisTab,
        onChanged: (index) => setState(() => _activeAnalysisTab = index),
      ),
      const SizedBox(height: AppSpacing.lg),
      if (_activeAnalysisTab == 0)
        ..._buildBasicTabCards(nvc)
      else
        ..._buildProfessionalTab(nvc),
      PatternChips(current: _buildDraftRecord().copyWith(nvc: nvc)),
      const AiNotice(),
    ];
  }

  /// 基础分析 Tab：观察 / 感受 / 需要 / 行动 Tips（详情页只读展示）。
  List<Widget> _buildBasicTabCards(NVCAnalysis nvc) {
    final insight = nvc.request ??
        nvc.insight ??
        JournalCopy.of(context).text("尝试在双方情绪平稳时，以“我”开头表达感受，而非指责。");
    return [
      NVCInfoCard(
        icon: Icons.remove_red_eye_outlined,
        iconColor: const Color(0xFF42736A),
        iconBgColor: const Color(0xFFE6F1ED),
        title: AppLocalizations.resolve(context).observationTitle,
        content: Text(nvc.observation, style: AppTypography.detailBody),
      ),
      const SizedBox(height: AppSpacing.md),
      NVCInfoCard(
        icon: Icons.favorite,
        iconColor: const Color(0xFFA35C2A),
        iconBgColor: const Color(0xFFFAEDDB),
        title: AppLocalizations.resolve(context).feelingsTitle,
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
        iconColor: const Color(0xFF42736A),
        iconBgColor: const Color(0xFFE6F1ED),
        title: AppLocalizations.resolve(context).needsTitle,
        content: Text(
          nvc.needs.map((n) => n.need).join('、'),
          style: AppTypography.detailBody,
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      NVCInfoCard(
        icon: Icons.lightbulb_outline,
        iconColor: const Color(0xFF906326),
        iconBgColor: const Color(0xFFF9F0DB),
        title: (AppLocalizations.of(context) ??
                AppLocalizations(Localizations.localeOf(context)))
            .actionIdeas,
        content: NVCActionTipsContent(
          text: insight,
          style: AppTypography.detailBody,
        ),
      ),
    ];
  }

  /// 专业分析 Tab：已生成结果置顶 + 方法列表（推荐第一），常驻入口。
  List<Widget> _buildProfessionalTab(NVCAnalysis nvc) {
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
    // 已生成结果的方法不再出现在下方列表（避免与顶部摘要卡重复）。
    final generatedTypes = _deepAnalyses.map((item) => item.type).toSet();
    final available = recommendations
        .where((item) => !generatedTypes.contains(item.type.name))
        .toList();
    final ordered = [
      ...available.where((item) => item.type == recommendedType),
      ...available.where((item) => item.type != recommendedType),
    ];

    return [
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
        const SizedBox(height: AppSpacing.xs),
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
    ];
  }

  /// 未分析记录：保留「感受标签 + 触发 NVC 分析」入口。
  List<Widget> _buildUnanalyzedSection() {
    final t = AppLocalizations.of(context) ??
        AppLocalizations(Localizations.localeOf(context));
    return [
      JournalGroup(children: [
        JournalRow(
            icon: Icons.favorite_border_rounded,
            emphasized: true,
            title: _selectedMoods.isEmpty
                ? t.newFeeling
                : _selectedMoods.map(JournalCopy.of(context).text).join('、'),
            onTap: _editMoodTags,
            trailing: const Icon(Icons.edit_outlined,
                size: 19, color: AppColors.primary)),
        JournalRow(
            icon: Icons.auto_awesome_outlined,
            emphasized: true,
            title: t.emotionInputAnalyze,
            onTap: _isAnalyzing ? null : _triggerNVCAnalysis,
            trailing: _isAnalyzing
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : null),
      ])
    ];
  }

  @override
  Widget build(BuildContext context) {
    final nvc = widget.record.nvc;
    final dateText = formatRecordDateTime(_selectedDateTime,
        languageCode: Localizations.localeOf(context).languageCode);
    final width = MediaQuery.sizeOf(context).width;
    final measure = TextPainter(
        text: TextSpan(text: dateText, style: AppTypography.appBarTitle),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context))
      ..layout();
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
            )),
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
        // 处理需要AI授权的情况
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
                      child: Center(child: dateButton)))
              : null,
          centerTitle: true,
          actions: [
            // 分享按钮（使用 IconButton 保证在 AppBar 中始终可见）
            IconButton(
              onPressed: () => SharePosterScreen.show(
                context: context,
                record: _buildDraftRecord(),
              ),
              icon: const Icon(Icons.share_outlined,
                  size: 22, color: AppColors.primary),
              tooltip: AppLocalizations.resolve(context).exportActionShare,
            ),
            const SizedBox(width: 4),
            // 删除按钮（使用 IconButton 避免与分享按钮争抢空间导致被挤出）
            IconButton(
              onPressed: _deleteRecord,
              icon: const Icon(Icons.delete_outline,
                  size: 22, color: Color(0xFFB14E43)),
              tooltip: AppLocalizations.resolve(context).actionDelete,
            ),
          ],
        ),
        bottomNavigationBar: Container(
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
                onPressed: _saveAndClose,
                style: TextButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
                  ),
                ),
                child: Text(
                  AppLocalizations.resolve(context).actionDone,
                  style: AppTypography.buttonLarge,
                ),
              ),
            ),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.pageHorizontal),
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 原文引文卡
              if (widget.record.audioUrl?.isNotEmpty == true)
                VoicePlayer(path: widget.record.audioUrl!),
              TranscriptionQuote(text: widget.record.transcription),

              const SizedBox(height: AppSpacing.lg),

              if (nvc != null)
                ..._buildAnalysisSection(nvc)
              else ...[
                ..._buildUnanalyzedSection(),
                PatternChips(current: _buildDraftRecord()),
              ],
            ],
          ),
        ),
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
            // 标题栏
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

            // 已选标签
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
                          horizontal: 12, vertical: 6),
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

            // 建议标签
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
                                horizontal: 14, vertical: 8),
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

            // 自定义输入标题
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

            // 自定义输入框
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
                            horizontal: 16, vertical: 12),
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

            // 按钮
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
