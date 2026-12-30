/// AI服务授权面板
/// 用于首次使用AI功能时请求用户授权，采用统一暖纸底部面板上滑呈现
library;

import 'package:mindflow/l10n/journal_copy.dart';
import 'package:mindflow/presentation/widgets/journal_ui.dart';
import 'package:mindflow/l10n/app_localizations.dart';
import 'package:mindflow/core/services/ai_auth_service.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_typography.dart';

class AIAuthDialog extends StatelessWidget {
  const AIAuthDialog({super.key, this.allowManualInput = false});

  final bool allowManualInput;

  static Future<bool> ensure(BuildContext context, AIAuthService service,
      {bool allowManualInput = false}) async {
    if (await service.isAuthorized) return true;
    if (!context.mounted ||
        await show(context: context, allowManualInput: allowManualInput) !=
            true) {
      return false;
    }
    await service.grant();
    return service.isAuthorized;
  }

  /// 显示授权底部面板（暖纸统一风格，支持自然上滑动画）
  static Future<bool?> show(
      {required BuildContext context, bool allowManualInput = false}) {
    return showJournalBottomSheet<bool>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      builder: (context) => AIAuthDialog(allowManualInput: allowManualInput),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings =
        AppLocalizations.of(context) ?? AppLocalizations(const Locale('zh'));
    return JournalSheetSurface(
      showHandle: false,
      padding: const EdgeInsets.fromLTRB(24, 26, 24, 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              strings.aiServiceAuth,
              style: AppTypography.modalTitle.copyWith(
                color: AppColors.primaryDark,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              strings.aiServiceAuthSubtitle,
              style: AppTypography.sectionTitle,
            ),
            const SizedBox(height: 8),
            Text(
              strings.aiExplain,
              style: AppTypography.modalBody.copyWith(fontSize: 14),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  foregroundColor: AppColors.primary,
                ),
                onPressed: () => _openPrivacyPolicy(context),
                child: Text(strings.aiPolicy),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: JournalAction(
                strings.aiAgree,
                onPressed: () {
                  AppHaptics.light();
                  Navigator.of(context).pop(true);
                },
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  foregroundColor: AppColors.textMuted,
                  shape: const StadiumBorder(),
                ),
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(
                  allowManualInput ? strings.aiManualInput : strings.aiDecline,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openPrivacyPolicy(BuildContext context) async {
    const url =
        'https://lucky-geranium-802.notion.site/Shunji-2fe407f7a70180c79746dbc59ad9a19d?pvs=74';
    final uri = Uri.parse(url);
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      showJournalSnackBar(context, JournalCopy.of(context).text("无法打开隐私政策链接"));
    }
  }
}
