import 'package:mindflow/l10n/journal_copy.dart';
import 'package:flutter/material.dart';

class JournalScreen extends StatelessWidget {
  const JournalScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(JournalCopy.of(context).text("日记")),
      ),
      body: Center(
        child: Text(JournalCopy.of(context).text("日记页面 - 待实现")),
      ),
    );
  }
}
