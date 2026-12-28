import 'package:mindflow/l10n/journal_copy.dart';
import 'package:mindflow/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_typography.dart';
import 'journal_ui.dart';

/// NVC分析错误面板
/// 当 AI 分析失败时，以统一暖纸底部面板给出清晰的恢复路径
class NVCErrorDialog extends StatelessWidget {
  final VoidCallback onRetry;
  final VoidCallback onSaveText;

  const NVCErrorDialog({
    super.key,
    required this.onRetry,
    required this.onSaveText,
  });

  static Future<NVCErrorAction?> show({
    required BuildContext context,
  }) {
    return showJournalBottomSheet<NVCErrorAction>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      builder: (context) => NVCErrorDialog(
        onRetry: () => Navigator.of(context).pop(NVCErrorAction.retry),
        onSaveText: () => Navigator.of(context).pop(NVCErrorAction.saveText),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n =
        AppLocalizations.of(context) ?? AppLocalizations(const Locale('zh'));
    return JournalSheetSurface(
      showHandle: false,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 6),
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(
                color: AppColors.accentLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.psychology_outlined,
                size: 32,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              l10n.aiUnavailable,
              textAlign: TextAlign.center,
              style: AppTypography.modalTitle.copyWith(
                color: AppColors.primaryDark,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              JournalCopy.of(context).text("可以先保存文本\n稍后再进行 NVC 分析"),
              textAlign: TextAlign.center,
              style: AppTypography.modalBody.copyWith(
                fontSize: 15,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 26),
            SizedBox(
              width: double.infinity,
              child: JournalAction(
                JournalCopy.of(context).text("立即重试"),
                onPressed: () {
                  AppHaptics.light();
                  onRetry();
                },
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: JournalAction(
                JournalCopy.of(context).text("先保存文本"),
                secondary: true,
                onPressed: () {
                  AppHaptics.selection();
                  onSaveText();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// NVC错误对话框的操作枚举
enum NVCErrorAction {
  retry, // 立即重试
  saveText, // 保存文本
}
