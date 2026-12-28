import 'package:mindflow/l10n/journal_copy.dart';
import '../../../domain/usecases/build_recurring_pattern_usecase.dart';
import 'package:mindflow/l10n/app_localizations.dart';
import 'package:mindflow/presentation/widgets/journal_ui.dart';
import 'package:mindflow/presentation/screens/records/local_history.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_typography.dart';
import '../../../domain/entities/weekly_analysis.dart';

class WeeklyAnalysisSection extends StatefulWidget {
  const WeeklyAnalysisSection({super.key, required this.analysis});
  final WeeklyAnalysis analysis;
  @override
  State<WeeklyAnalysisSection> createState() => _WeeklyAnalysisSectionState();
}

class _WeeklyAnalysisSectionState extends State<WeeklyAnalysisSection> {
  TagKind selected = TagKind.mood;
  @override
  Widget build(BuildContext context) {
    final t =
        AppLocalizations.of(context) ?? AppLocalizations(const Locale('zh'));
    final a = widget.analysis;
    final stats = {
      t.entryCount: a.totalRecords.toString(),
      t.daysActive: a.activeDays.toString(),
      if (a.peakTimeBucket != null)
        t.peakSlot: JournalCopy.of(context).text(a.peakTimeBucket!),
      if (a.busiestWeekday != null)
        t.peakDay: JournalCopy.of(context).text(a.busiestWeekday!),
    };
    final options = {
      if (a.topMoods.isNotEmpty) TagKind.mood: t.topFeelings,
      if (a.topNeeds.isNotEmpty) TagKind.need: t.topNeeds,
    };
    final kind =
        options.containsKey(selected) ? selected : options.keys.firstOrNull;
    final items = kind == TagKind.mood ? a.topMoods : a.topNeeds;
    return Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(t.weekStats, style: AppTypography.sectionTitle),
          const SizedBox(height: 12),
          LayoutBuilder(builder: (context, box) {
            final columns =
                box.maxWidth >= 328 * MediaQuery.textScalerOf(context).scale(1)
                    ? stats.length
                    : 2;
            return Wrap(runSpacing: 16, children: [
              for (final stat in stats.entries)
                SizedBox(
                    width: box.maxWidth / columns,
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(stat.key, style: AppTypography.sectionSubtle),
                          const SizedBox(height: 4),
                          Text(stat.value, style: AppTypography.modalTitle),
                        ]))
            ]);
          }),
          if (a.changesSummary.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final change in a.changesSummary.take(2))
              Text(_localizedChange(JournalCopy.of(context), change),
                  style: AppTypography.bodySecondary),
          ],
          if (kind != null) ...[
            const Divider(height: 32, color: AppColors.divider),
            if (options.length > 1)
              Align(
                  alignment: Alignment.centerLeft,
                  child: JournalChoice<TagKind>(
                      items: options,
                      selected: kind,
                      onChanged: (k) => setState(() => selected = k)))
            else
              Text(options[kind]!, style: AppTypography.sectionTitle),
            const SizedBox(height: 8),
            for (final item in items) _TagRow(item: item, kind: kind),
          ],
        ]));
  }
}

class _TagRow extends StatelessWidget {
  const _TagRow({required this.item, required this.kind});
  final WeeklyTagStat item;
  final TagKind kind;
  @override
  Widget build(BuildContext context) {
    final zh = Localizations.localeOf(context).languageCode == 'zh' ||
        AppLocalizations.of(context) == null;
    final copy = JournalCopy.of(context);
    final local = zh || copy.language == 'ja' || copy.language == 'ko';
    final delta = item.vsLastWeek;
    final detail = [
      if (item.avgIntensity != null)
        '${local ? copy.text("强度") : "Intensity"} ${item.avgIntensity!.toStringAsFixed(1)}',
      if (delta != null && delta != 0)
        '${local ? copy.text("较上周") : "vs last week"} ${delta > 0 ? "+" : ""}$delta',
    ].join(' · ');
    final fraction =
        item.percentage.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
    return Material(
        color: Colors.transparent,
        child: InkWell(
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) =>
                        HistoryList(tag: (label: item.label, kind: kind)))),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(children: [
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text(copy.text(item.label),
                            style: AppTypography.bodyPrimary
                                .copyWith(fontWeight: FontWeight.w600)),
                        if (detail.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(detail, style: AppTypography.sectionSubtle),
                        ],
                      ])),
                  const SizedBox(width: 8),
                  Text(
                      '${item.count}${zh ? " 次" : local ? copy.text("次数") : ""} · $fraction%',
                      style: AppTypography.bodySecondary),
                  const Icon(Icons.chevron_right_rounded,
                      size: 18, color: AppColors.textMuted),
                ]))));
  }
}

// Cached summaries keep the language-neutral counts and original tag identity.
// Translate only sentences emitted by BuildWeeklyAnalysisUseCase.
String _localizedChange(JournalCopy copy, String source) {
  if (copy.language != 'ja' && copy.language != 'ko') return source;
  final count = RegExp(r'^本周记录数较上周(增加|减少) (\d+) 条$').firstMatch(source);
  if (count != null) return copy.text('本周记录数较上周${count[1]} {0} 条', [count[2]]);
  final tag = RegExp(r'^“(.+)”比上周(多|少)出现 (\d+) 次$').firstMatch(source);
  if (tag != null) {
    return copy.text('“{0}”比上周${tag[2]}出现 {1} 次', [copy.text(tag[1]!), tag[3]]);
  }
  return source;
}
