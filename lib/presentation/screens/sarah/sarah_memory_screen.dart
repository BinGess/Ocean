import 'package:flutter/material.dart';
import '../../../core/services/sarah_companion_service.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_typography.dart';
import '../../../l10n/app_localizations.dart';
import '../../widgets/journal_ui.dart';
import '../../widgets/sarah_avatar.dart';

/// 「Sarah 记得的你」透明记忆与边界档案页
///
/// 核心原则：
/// 1. 所有长期记忆对用户 100% 透明，可手动补充、随时修改、单条遗忘或一键清空
/// 2. 回应风格（温柔安抚 / 理性梳理 / 简短陪伴）与暂停记忆开关随时可调
/// 3. 「不想再提的话题」对全员永久免费开放，添加后立即过滤已有记忆并停止未来捕获
class SarahMemoryScreen extends StatefulWidget {
  const SarahMemoryScreen({super.key, this.service});

  final SarahCompanionService? service;

  @override
  State<SarahMemoryScreen> createState() => _SarahMemoryScreenState();
}

class _SarahMemoryScreenState extends State<SarahMemoryScreen> {
  late final SarahCompanionService _sarah;
  final TextEditingController _avoidController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _sarah = widget.service ?? SarahCompanionService.resolve();
    _sarah.addListener(_onServiceChanged);
  }

  @override
  void dispose() {
    _sarah.removeListener(_onServiceChanged);
    _avoidController.dispose();
    super.dispose();
  }

  void _onServiceChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _addAvoidTopic() async {
    final text = _avoidController.text.trim();
    if (text.isEmpty) return;
    _avoidController.clear();
    AppHaptics.light();
    await _sarah.addAvoidTopic(text);
  }

  Future<void> _showUpsertMemorySheet({SarahMemoryItem? existing}) async {
    final l10n = AppLocalizations.resolve(context);
    final controller = TextEditingController(text: existing?.content ?? '');
    SarahMemoryCategory selectedCategory =
        existing?.category ?? SarahMemoryCategory.care;

    await showJournalBottomSheet<void>(
      context: context,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return JournalSheetSurface(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      existing == null
                          ? l10n.sarahMemoryAdd
                          : l10n.sarahMemoryEdit,
                      textAlign: TextAlign.center,
                      style: AppTypography.modalTitle,
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final cat in SarahMemoryCategory.values)
                          ChoiceChip(
                            label: Text(_categoryTitle(l10n, cat)),
                            selected: selectedCategory == cat,
                            selectedColor: AppColors.navPill,
                            backgroundColor: AppColors.bgPrimary,
                            labelStyle: AppTypography.chipLabel.copyWith(
                              color: selectedCategory == cat
                                  ? AppColors.primaryDark
                                  : AppColors.textSecondary,
                              fontWeight: selectedCategory == cat
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                            side: BorderSide(
                              color: selectedCategory == cat
                                  ? AppColors.primary
                                  : AppColors.borderLight,
                            ),
                            onSelected: (_) {
                              setSheetState(() => selectedCategory = cat);
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.bgPrimary,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: TextField(
                        key: const ValueKey('sarah-memory-editor-input'),
                        controller: controller,
                        autofocus: true,
                        minLines: 2,
                        maxLines: 4,
                        style: AppTypography.bodyPrimary.copyWith(
                          fontSize: 15,
                          color: AppColors.warmInk,
                        ),
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    JournalAction(
                      l10n.save,
                      key: const ValueKey('sarah-memory-editor-save'),
                      onPressed: () async {
                        final text = controller.text.trim();
                        if (text.isEmpty) return;
                        await _sarah.upsertMemory(
                          id: existing?.id,
                          category: selectedCategory,
                          content: text,
                          sourceLabel: existing?.sourceLabel,
                        );
                        if (sheetContext.mounted) {
                          Navigator.of(sheetContext).pop();
                        }
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _confirmClearAll(AppLocalizations l10n) async {
    final confirmed = await showJournalConfirmSheet(
      context: context,
      title: l10n.sarahMemoryClearAll,
      message: l10n.sarahMemoryClearConfirm,
      confirmLabel: l10n.sarahMemoryClearAll,
      cancelLabel: l10n.cancel,
      destructive: true,
      icon: Icons.delete_sweep_outlined,
    );
    if (confirmed == true && mounted) {
      await _sarah.clearAllMemories();
    }
  }

  String _categoryTitle(AppLocalizations l10n, SarahMemoryCategory category) {
    return switch (category) {
      SarahMemoryCategory.care => l10n.sarahMemoryCatCare,
      SarahMemoryCategory.trigger => l10n.sarahMemoryCatTrigger,
      SarahMemoryCategory.soothe => l10n.sarahMemoryCatSoothe,
    };
  }

  IconData _categoryIcon(SarahMemoryCategory category) {
    return switch (category) {
      SarahMemoryCategory.care => Icons.favorite_border_rounded,
      SarahMemoryCategory.trigger => Icons.bolt_outlined,
      SarahMemoryCategory.soothe => Icons.spa_outlined,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.resolve(context);
    final memories = _sarah.getMemories();
    final avoidTopics = _sarah.getAvoidTopics();
    final currentStyle = _sarah.responseStyle;

    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      appBar: journalBar(
        l10n.sarahMemoryTitle,
        actions: [
          if (memories.isNotEmpty)
            IconButton(
              key: const ValueKey('sarah-memory-clear-all-button'),
              tooltip: l10n.sarahMemoryClearAll,
              onPressed: () => _confirmClearAll(l10n),
              icon: const Icon(
                Icons.delete_sweep_outlined,
                color: AppColors.danger,
                size: 22,
              ),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── 顶部档案引言头（本屏唯一 Sarah 插画） ────────────────────
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFDF8),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.borderLight, width: 0.9),
              ),
              child: Row(
                children: [
                  const SarahAvatar(
                    pose: SarahPose.reading,
                    size: 56,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      l10n.sarahMemorySubtitle,
                      style: AppTypography.bodySecondary.copyWith(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                        height: 1.55,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // ── 回应风格与暂停记忆开关 ────────────────────────────────────
            Text(
              l10n.sarahMemoryStyleSection,
              style: AppTypography.sectionTitle.copyWith(
                color: AppColors.warmInk,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.bgCard,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.borderLight, width: 0.8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  JournalChoice<SarahResponseStyle>(
                    items: {
                      SarahResponseStyle.warm: l10n.sarahStyleWarmTitle,
                      SarahResponseStyle.rational: l10n.sarahStyleRationalTitle,
                      SarahResponseStyle.brief: l10n.sarahStyleBriefTitle,
                    },
                    selected: currentStyle,
                    onChanged: (style) => _sarah.setResponseStyle(style),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Divider(height: 1, color: AppColors.divider),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.sarahMemoryPauseTitle,
                              style: AppTypography.menuTitle.copyWith(
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              l10n.sarahMemoryPauseSubtitle,
                              style: AppTypography.menuSubtitle,
                            ),
                          ],
                        ),
                      ),
                      Switch.adaptive(
                        key: const ValueKey('sarah-memory-pause-switch'),
                        value: _sarah.isMemoryPaused,
                        activeTrackColor: AppColors.primary,
                        onChanged: (v) => _sarah.setMemoryPaused(v),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // ── 透明记忆条目列表 ──────────────────────────────────────────
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    l10n.sarahMemoryTitle,
                    style: AppTypography.sectionTitle.copyWith(
                      color: AppColors.warmInk,
                      fontSize: 16,
                    ),
                  ),
                ),
                TextButton.icon(
                  key: const ValueKey('sarah-memory-add-button'),
                  onPressed: () => _showUpsertMemorySheet(),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(l10n.sarahMemoryAdd),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primaryDark,
                    textStyle: AppTypography.buttonMedium.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (memories.isEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.bgCard,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.borderLight, width: 0.8),
                ),
                child: Text(
                  l10n.sarahMemoryEmpty,
                  style: AppTypography.bodySecondary.copyWith(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                    height: 1.62,
                  ),
                ),
              )
            else
              for (final cat in SarahMemoryCategory.values)
                ..._buildCategoryGroup(
                  l10n,
                  cat,
                  memories.where((m) => m.category == cat).toList(),
                ),

            const SizedBox(height: 26),

            // ── 永久免费：「不想再提的话题」屏蔽词 ────────────────────────
            Text(
              l10n.sarahAvoidSectionTitle,
              style: AppTypography.sectionTitle.copyWith(
                color: AppColors.warmInk,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.sarahAvoidSectionDesc,
              style: AppTypography.sectionSubtle,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.bgCard,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.borderLight, width: 0.8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.bgPrimary,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.borderLight),
                          ),
                          child: TextField(
                            key: const ValueKey('sarah-avoid-topic-input'),
                            controller: _avoidController,
                            textInputAction: TextInputAction.done,
                            style: AppTypography.bodySecondary.copyWith(
                              fontSize: 14,
                              color: AppColors.warmInk,
                            ),
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              isDense: true,
                              hintText: l10n.sarahAvoidAddHint,
                              hintStyle: AppTypography.bodySecondary.copyWith(
                                fontSize: 13,
                                color: AppColors.textMuted,
                              ),
                            ),
                            onSubmitted: (_) => _addAvoidTopic(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        key: const ValueKey('sarah-avoid-topic-add-btn'),
                        onPressed: _addAvoidTopic,
                        style: TextButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(60, 40),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          l10n.sarahAvoidAddBtn,
                          style: AppTypography.chipLabel.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (avoidTopics.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: avoidTopics
                          .map(
                            (topic) => Container(
                              padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
                              decoration: BoxDecoration(
                                color: AppColors.bgCardSecondary,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: AppColors.borderLight),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    topic,
                                    style: AppTypography.tagLabel.copyWith(
                                      fontSize: 13,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  InkWell(
                                    key: ValueKey(
                                      'sarah-avoid-remove-$topic',
                                    ),
                                    onTap: () => _sarah.removeAvoidTopic(topic),
                                    borderRadius: BorderRadius.circular(999),
                                    child: const Icon(
                                      Icons.close_rounded,
                                      size: 16,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildCategoryGroup(
    AppLocalizations l10n,
    SarahMemoryCategory category,
    List<SarahMemoryItem> items,
  ) {
    if (items.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 8),
        child: Row(
          children: [
            Icon(
              _categoryIcon(category),
              size: 16,
              color: AppColors.accent,
            ),
            const SizedBox(width: 6),
            Text(
              _categoryTitle(l10n, category),
              style: AppTypography.recordsMeta.copyWith(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
      for (final item in items)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFDF8),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.borderLight, width: 0.8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.content,
                  style: AppTypography.bodyPrimary.copyWith(
                    fontSize: 15,
                    color: AppColors.warmInk,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (item.sourceLabel.isNotEmpty)
                      Text(
                        item.sourceLabel,
                        style: AppTypography.recordsMeta.copyWith(
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      ),
                    const Spacer(),
                    TextButton(
                      key: ValueKey('sarah-memory-edit-${item.id}'),
                      onPressed: () => _showUpsertMemorySheet(existing: item),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(44, 32),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        foregroundColor: AppColors.primaryDark,
                      ),
                      child: Text(
                        l10n.sarahMemoryEdit,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    TextButton(
                      key: ValueKey('sarah-memory-forget-${item.id}'),
                      onPressed: () => _sarah.deleteMemory(item.id),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(44, 32),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        foregroundColor: AppColors.danger,
                      ),
                      child: Text(
                        l10n.sarahMemoryForget,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
    ];
  }
}
