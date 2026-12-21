import 'package:flutter/material.dart';
import 'journal_ui.dart';

/// 删除确认面板
/// 统一复用暖纸风格确认面板，保持与全应用视觉与交互一致
class DeleteConfirmationDialog extends StatelessWidget {
  final String title;
  final String message;
  final VoidCallback onConfirm;

  const DeleteConfirmationDialog({
    super.key,
    this.title = '确认删除',
    this.message = '确定要删除这条记录吗？删除后无法恢复。',
    required this.onConfirm,
  });

  static Future<bool?> show({
    required BuildContext context,
    String? title,
    String? message,
  }) {
    return showJournalConfirmSheet(
      context: context,
      title: title ?? '确认删除',
      message: message ?? '确定要删除这条记录吗？删除后无法恢复。',
      confirmLabel: '删除',
      cancelLabel: '取消',
      destructive: true,
      icon: Icons.delete_outline_rounded,
    );
  }

  @override
  Widget build(BuildContext context) {
    return JournalSheetSurface(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: JournalAction(
              '删除',
              destructive: true,
              onPressed: onConfirm,
            ),
          ),
        ],
      ),
    );
  }
}
