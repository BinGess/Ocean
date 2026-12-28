import 'package:mindflow/l10n/journal_copy.dart';
import 'package:flutter/material.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_typography.dart';
import 'journal_ui.dart';

class MoodSelectionModal extends StatefulWidget {
  final List<String> initialSelectedMoods;
  final Function(List<String>) onConfirm;

  const MoodSelectionModal({
    super.key,
    this.initialSelectedMoods = const [],
    required this.onConfirm,
  });

  @override
  State<MoodSelectionModal> createState() => _MoodSelectionModalState();

  static Future<List<String>?> show({
    required BuildContext context,
    List<String> initialSelectedMoods = const [],
  }) {
    return showJournalBottomSheet<List<String>>(
      context: context,
      builder: (context) => MoodSelectionModal(
        initialSelectedMoods: initialSelectedMoods,
        onConfirm: (moods) => Navigator.of(context).pop(moods),
      ),
    );
  }
}

class _MoodSelectionModalState extends State<MoodSelectionModal> {
  late List<String> _selectedMoods;

  // 预定义情绪列表
  final List<String> _moods = [
    '开心',
    '兴奋',
    '感激',
    '平静',
    '放松',
    '焦虑',
    '担心',
    '害怕',
    '紧张',
    '压力',
    '生气',
    '愤怒',
    '烦躁',
    '委屈',
    '挫败',
    '悲伤',
    '失望',
    '孤独',
    '疲惫',
    '无聊',
  ];

  @override
  void initState() {
    super.initState();
    _selectedMoods = List.from(widget.initialSelectedMoods);
  }

  void _toggleMood(String mood) {
    setState(() {
      if (_selectedMoods.contains(mood)) {
        AppHaptics.selection();
        _selectedMoods.remove(mood);
      } else {
        if (_selectedMoods.length < 3) {
          AppHaptics.selection();
          _selectedMoods.add(mood);
        } else {
          AppHaptics.light();
          showJournalSnackBar(
              context, JournalCopy.of(context).text("最多选择 3 个情绪"));
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.72,
      ),
      child: JournalSheetSurface(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  JournalCopy.of(context).text("选择情绪"),
                  style: AppTypography.modalTitle.copyWith(
                    color: AppColors.primaryDark,
                  ),
                ),
                TextButton(
                  onPressed: () {
                    AppHaptics.light();
                    widget.onConfirm(_selectedMoods);
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    textStyle: AppTypography.actionLabel,
                  ),
                  child: Text(JournalCopy.of(context).text("确定")),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              JournalCopy.of(context).text("你现在的感受是什么？（最多选 3 个）"),
              style: AppTypography.sectionSubtle,
            ),
            const SizedBox(height: 16),
            Flexible(
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _moods.map((mood) {
                    final isSelected = _selectedMoods.contains(mood);
                    return FilterChip(
                      label: Text(JournalCopy.of(context).text(mood)),
                      selected: isSelected,
                      onSelected: (_) => _toggleMood(mood),
                      backgroundColor: AppColors.bgPrimary,
                      selectedColor: AppColors.navPill,
                      checkmarkColor: AppColors.primaryDark,
                      side: BorderSide(
                        color: isSelected
                            ? AppColors.primary.withValues(alpha: 0.4)
                            : AppColors.borderLight,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      labelStyle: AppTypography.tagLabel.copyWith(
                        color: isSelected
                            ? AppColors.primaryDark
                            : AppColors.textSecondary,
                        fontWeight:
                            isSelected ? FontWeight.w600 : FontWeight.w500,
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
