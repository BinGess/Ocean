import '../../../core/theme/app_motion.dart';
import '../../widgets/insights/report_body.dart';
import 'package:mindflow/presentation/widgets/journal_ui.dart';
import 'package:mindflow/presentation/widgets/insights/mood_trend_section.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/theme/app_typography.dart';
import '../../../l10n/app_localizations.dart';
import '../../bloc/insight/insight_bloc.dart';
import '../../bloc/insight/insight_state.dart';
import '../../bloc/insight/insight_event.dart';
import '../../widgets/insights/weekly_analysis_section.dart';
import '../../../core/di/injection.dart';
import '../../../core/services/ocean_account_service.dart';
import 'history_reports_screen.dart';
import '../share/share_insight_screen.dart';

class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key});

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  StreamSubscription<void>? _accountDataSubscription;

  @override
  void initState() {
    super.initState();
    // 加载当前周的洞察（优先使用缓存）
    context.read<InsightBloc>().add(const InsightLoadCurrentWeek());
    if (getIt.isRegistered<OceanAccountDataRefreshService>()) {
      _accountDataSubscription =
          getIt<OceanAccountDataRefreshService>().changes.listen((_) {
        if (mounted) {
          context.read<InsightBloc>().add(const InsightAccountDataChanged());
        }
      });
    }
  }

  @override
  void dispose() {
    _accountDataSubscription?.cancel();
    super.dispose();
  }

  Future<void> _onRefresh() async {
    final bloc = context.read<InsightBloc>();
    final done = bloc.stream.firstWhere((s) =>
        s.status == InsightStatus.success || s.status == InsightStatus.error);
    bloc.add(const InsightGenerateCurrentWeek(preserveCurrentContent: true));
    await done;
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    return BlocConsumer<InsightBloc, InsightState>(
        listenWhen: (prev, next) =>
            next.status == InsightStatus.error &&
            prev.status != next.status &&
            next.currentReport != null,
        listener: (context, state) =>
            showJournalSnackBar(context, t.refreshFailed),
        builder: (context, state) {
          final report = state.currentReport;
          final analysis = state.weeklyAnalysis;
          final loading = state.status == InsightStatus.loading ||
              state.status == InsightStatus.generating;
          final range = report?.weekRange ??
              state.currentWeekRange ??
              analysis?.weekRange ??
              _getCurrentWeekRangeForDisplay();
          return Scaffold(
              backgroundColor: AppColors.bgPrimary,
              appBar: journalBar(t.weekReview, actions: [
                if (report != null)
                  IconButton(
                      tooltip: t.shareReview,
                      icon: const Icon(Icons.share_outlined),
                      onPressed: () => ShareInsightScreen.show(
                          context: context, report: report)),
                IconButton(
                    tooltip: t.pastReports,
                    icon: const Icon(Icons.history_rounded),
                    onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const HistoryReportsScreen()))),
              ]),
              body: SafeArea(
                  top: false,
                  child: RefreshIndicator(
                      onRefresh: _onRefresh,
                      color: AppColors.primary,
                      child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(20, 12, 20, 0),
                                child: Text(reportPeriod(context, range),
                                    style: AppTypography.pageMeta)),
                            const MoodTrendSection(),
                            if (analysis != null && analysis.totalRecords > 0)
                              WeeklyAnalysisSection(analysis: analysis),
                            if (loading && report == null)
                              const Center(
                                  child: Padding(
                                      padding: EdgeInsets.all(24),
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2)))
                            else if (report == null)
                              Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Center(
                                      child: state.status == InsightStatus.error
                                          ? TextButton(
                                              onPressed: _onRefresh,
                                              child: Text(t.retry))
                                          : Text(t.reviewPending,
                                              style:
                                                  AppTypography.sectionSubtle)))
                            else
                              ReportBody(
                                  report: report,
                                  onRefresh: _onRefresh,
                                  loading: loading),
                            const SizedBox(height: 32),
                          ]))));
        });
  }

  String _getCurrentWeekRangeForDisplay() {
    final now = DateTime.now();
    final monday = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: now.weekday - 1));
    final sunday = monday.add(const Duration(days: 6));

    String format(DateTime date) {
      return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    }

    return '${format(monday)} ~ ${format(sunday)}';
  }
}
