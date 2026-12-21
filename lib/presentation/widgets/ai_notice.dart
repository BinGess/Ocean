import 'package:flutter/material.dart';
import 'package:mindflow/core/theme/app_typography.dart';
import 'package:mindflow/l10n/app_localizations.dart';

class AiNotice extends StatelessWidget {
  const AiNotice({super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.xs, AppSpacing.md, AppSpacing.xs, AppSpacing.xs),
        child: Text(
          (AppLocalizations.of(context) ??
                  AppLocalizations(const Locale('zh')))
              .aiNotice,
          style: AppTypography.menuFootnote.copyWith(
            fontSize: 12,
            height: 1.45,
            letterSpacing: 0,
            color: AppColors.textTertiary.withValues(alpha: 0.78),
          ),
        ),
      );
}
