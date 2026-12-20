/// AI服务授权对话框
/// 用于首次使用AI功能时请求用户授权
library;

import 'package:mindflow/l10n/app_localizations.dart';
import 'package:mindflow/core/services/ai_auth_service.dart';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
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

  /// 显示授权对话框（带模糊背景，底部弹出）
  static Future<bool?> show(
      {required BuildContext context, bool allowManualInput = false}) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (context) => AIAuthDialog(allowManualInput: allowManualInput),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings =
        AppLocalizations.of(context) ?? AppLocalizations(const Locale("zh"));
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.12),
                blurRadius: 24,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 标题行：文字 + 盾牌图标
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          strings.aiServiceAuth,
                          style: AppTypography.modalTitle,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF0E6),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.shield_outlined,
                          size: 26,
                          color: AppColors.accent,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // 正文内容块（米色背景）
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7F0E8),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                        [strings.aiServiceAuthSubtitle, strings.aiExplain]
                            .join('\n\n'),
                        style: AppTypography.modalBody),
                  ),
                  const SizedBox(height: 20),

                  // 隐私政策链接
                  Center(
                    child: GestureDetector(
                      onTap: () => _openPrivacyPolicy(context),
                      child: Text(
                        strings.aiPolicy,
                        style: AppTypography.modalCaption,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // 同意按钮
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(true),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 17),
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        strings.aiAgree,
                        textAlign: TextAlign.center,
                        style: AppTypography.modalButtonPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 暂不开启
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(false),
                    child: Center(
                      child: Text(
                        allowManualInput
                            ? strings.aiManualInput
                            : strings.aiDecline,
                        style: AppTypography.modalBody.copyWith(
                          color: const Color(0xFF8F7760),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // 提示文字
                  Center(
                    child: Text(
                      strings.aiLater,
                      style: AppTypography.modalCaption,
                    ),
                  ),
                ],
              ),
            ),
          ),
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('无法打开隐私政策链接')),
      );
    }
  }
}
