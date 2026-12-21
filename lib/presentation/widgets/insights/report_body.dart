import 'package:flutter/material.dart';
import '../ai_notice.dart';
import '../../../core/theme/app_typography.dart';
import '../../../domain/entities/insight_report.dart';
import '../../../l10n/app_localizations.dart';

String reportPeriod(BuildContext context, String range,
    {bool includeYear = false}) {
  final parts = range.split('~');
  if (parts.length != 2) return range;
  final start = DateTime.tryParse(parts.first.trim());
  final end = DateTime.tryParse(parts.last.trim());
  if (start == null || end == null) return range;
  final dates = MaterialLocalizations.of(context);
  final years = includeYear || start.year != end.year;
  String label(DateTime date) {
    if (Localizations.localeOf(context).languageCode == 'zh') {
      return '${years ? "${date.year}年" : ""}${date.month}月${date.day}日';
    }
    return years
        ? dates.formatCompactDate(date)
        : dates.formatShortMonthDay(date);
  }

  return '${label(start)} - ${label(end)}';
}

/// Shared reading layout for current and archived reports.
class ReportBody extends StatelessWidget {
  const ReportBody(
      {super.key, required this.report, this.onRefresh, this.loading = false});
  final InsightReport report;
  final VoidCallback? onRefresh;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final body = AppTypography.bodyPrimary
        .copyWith(color: AppColors.textSecondary, height: 26 / 16);
    Widget heading(String title) => Semantics(
        header: true,
        child: Text(title,
            style: AppTypography.sectionTitle.copyWith(
                color: AppColors.warmInk, fontSize: 17, height: 23 / 17)));
    final pattern = report.patternHypothesis;
    final highlights = {
      for (final tag in pattern.highlightTags) tag.key: tag.value
    };
    final spans = <InlineSpan>[];
    pattern.text.splitMapJoin(RegExp(r'\{(\w+)\}'), onMatch: (m) {
      spans.add(TextSpan(
          text: highlights[m[1]] ?? m[0],
          style: const TextStyle(
              color: AppColors.primaryDark, fontWeight: FontWeight.w600)));
      return '';
    }, onNonMatch: (text) {
      spans.add(TextSpan(text: text));
      return '';
    });
    return Center(
        child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        Expanded(child: heading(t.emotionOverview)),
                        if (onRefresh != null)
                          IconButton(
                              tooltip: t.reviewRefresh,
                              onPressed: loading ? null : onRefresh,
                              icon: loading
                                  ? const SizedBox.square(
                                      dimension: 18,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2))
                                  : const Icon(Icons.refresh_rounded,
                                      color: AppColors.primary)),
                      ]),
                      const SizedBox(height: 8),
                      Text(report.emotionOverview.summary, style: body),
                      if (report.highFrequencyEmotions.isNotEmpty) ...[
                        const Divider(height: 36, color: AppColors.divider),
                        heading(t.highFrequencySituations),
                        for (final emotion in report.highFrequencyEmotions) ...[
                          const SizedBox(height: 12),
                          Text(emotion.time,
                              style: AppTypography.sectionSubtle),
                          const SizedBox(height: 4),
                          Text(emotion.content, style: body),
                        ],
                      ],
                      if (pattern.text.trim().isNotEmpty) ...[
                        const Divider(height: 36, color: AppColors.divider),
                        heading(t.potentialNeeds),
                        const SizedBox(height: 8),
                        Text.rich(TextSpan(children: spans), style: body),
                      ],
                      if (report.actionSuggestions.isNotEmpty) ...[
                        const Divider(height: 36, color: AppColors.divider),
                        heading(t.actionSuggestions),
                        for (final suggestion in report.actionSuggestions) ...[
                          const SizedBox(height: 12),
                          Text(suggestion.title,
                              style:
                                  body.copyWith(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 4),
                          Text(suggestion.content, style: body),
                        ],
                      ],
                      const SizedBox(height: 8),
                      const AiNotice(),
                    ]))));
  }
}
