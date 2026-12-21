import 'package:flutter/material.dart';
import 'package:mindflow/core/theme/app_typography.dart';
import 'package:mindflow/l10n/app_localizations.dart';

class AiNotice extends StatelessWidget {
  const AiNotice({super.key});
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.xs, AppSpacing.sm, AppSpacing.xs, 0),
      child: Text(AppLocalizations.of(context)!.aiNotice,
          style: AppTypography.menuFootnote));
}
