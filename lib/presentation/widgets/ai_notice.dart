import 'package:mindflow/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class AiNotice extends StatelessWidget {
  const AiNotice({super.key});
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Text(
          (AppLocalizations.of(context) ?? AppLocalizations(const Locale("zh")))
              .aiNotice,
          style: Theme.of(context).textTheme.bodySmall));
}
