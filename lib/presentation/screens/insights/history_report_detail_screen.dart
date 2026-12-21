import 'package:mindflow/l10n/app_localizations.dart';
import 'package:mindflow/presentation/widgets/journal_ui.dart';
import '../../widgets/insights/report_body.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_typography.dart';
import '../../../domain/entities/insight_report.dart';
import '../share/share_insight_screen.dart';

class HistoryReportDetailScreen extends StatelessWidget {
  const HistoryReportDetailScreen({super.key, required this.report});
  final InsightReport report;
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    return Scaffold(
        backgroundColor: AppColors.bgPrimary,
        appBar: journalBar(t.pastReports, actions: [
          IconButton(
              tooltip: t.shareReview,
              icon: const Icon(Icons.share_outlined),
              onPressed: () =>
                  ShareInsightScreen.show(context: context, report: report)),
        ]),
        body: SafeArea(
            top: false,
            child:
                ListView(padding: const EdgeInsets.only(bottom: 32), children: [
              Center(
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: SizedBox(
                          width: double.infinity,
                          child: Padding(
                              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                              child: Text(
                                  reportPeriod(context, report.weekRange,
                                      includeYear: true),
                                  style: AppTypography.pageMeta))))),
              ReportBody(report: report),
            ])));
  }
}
