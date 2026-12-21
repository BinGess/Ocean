import 'package:mindflow/l10n/app_localizations.dart';
import 'package:mindflow/presentation/widgets/journal_ui.dart';
import '../../widgets/insights/report_body.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/di/injection.dart';
import '../../../domain/entities/insight_report_cache.dart';
import '../../../domain/repositories/insight_repository.dart';
import 'history_report_detail_screen.dart';

class HistoryReportsScreen extends StatefulWidget {
  const HistoryReportsScreen({super.key});

  @override
  State<HistoryReportsScreen> createState() => _HistoryReportsScreenState();
}

class _HistoryReportsScreenState extends State<HistoryReportsScreen> {
  late Future<List<InsightReportCache>> _future;

  @override
  void initState() {
    super.initState();
    _future = getIt<InsightRepository>().getAllCachedInsightReports();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    return Scaffold(
        backgroundColor: AppColors.bgPrimary,
        appBar: journalBar(t.pastReports),
        body: SafeArea(
            top: false,
            child: FutureBuilder<List<InsightReportCache>>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(
                        child: CircularProgressIndicator(
                            color: AppColors.primary));
                  }
                  if (snapshot.hasError) {
                    return Center(
                        child: TextButton(
                            onPressed: () => setState(() => _future =
                                getIt<InsightRepository>()
                                    .getAllCachedInsightReports()),
                            child: Text(t.retry)));
                  }
                  final items = snapshot.requireData;
                  if (items.isEmpty) {
                    return Center(
                        child: Text(t.noReports,
                            style: AppTypography.bodySecondary));
                  }
                  return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                      itemCount: items.length,
                      separatorBuilder: (_, __) =>
                          const Divider(height: 1, color: AppColors.divider),
                      itemBuilder: (context, index) {
                        final report = items[index].report;
                        return ListTile(
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 8),
                            title: Text(
                                reportPeriod(context, report.weekRange,
                                    includeYear: true),
                                style: AppTypography.sectionTitle
                                    .copyWith(color: AppColors.primaryDark)),
                            subtitle: Text(report.emotionOverview.summary,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.bodySecondary),
                            trailing: const Icon(Icons.chevron_right_rounded,
                                color: AppColors.textMuted),
                            onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                    builder: (_) => HistoryReportDetailScreen(
                                        report: report))));
                      });
                })));
  }
}
