import 'package:mindflow/presentation/widgets/journal_ui.dart';
import 'package:flutter/material.dart';
import 'package:mindflow/domain/entities/daily_mood_point.dart';
import 'package:mindflow/presentation/screens/records/local_history.dart';
import 'package:mindflow/l10n/app_localizations.dart';
import 'package:mindflow/core/theme/app_typography.dart';
import 'package:mindflow/presentation/widgets/daily_mood_picker.dart';

class MoodTrendSection extends StatefulWidget {
  const MoodTrendSection({super.key});
  @override
  State<MoodTrendSection> createState() => _MoodTrendSectionState();
}

class _MoodTrendSectionState extends State<MoodTrendSection> {
  int length = 7;
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day - length + 1);
    final dates = MaterialLocalizations.of(context);
    return Container(
        margin: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: AppColors.bgCard, borderRadius: BorderRadius.circular(20)),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(
              alignment: WrapAlignment.spaceBetween,
              runSpacing: 8,
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(t.trendTitle, style: AppTypography.sectionTitle),
                JournalChoice<int>(
                    items: {7: t.trendWeek, 30: t.trendMonth},
                    selected: length,
                    onChanged: (n) {
                      if (n != length) setState(() => length = n);
                    }),
              ]),
          const SizedBox(height: 14),
          LocalHistory<List<DailyMoodPoint>>(
              key: ValueKey(start),
              load: (s) => s.load(start, length),
              builder: (days) {
                final counts = <DailyMood, int>{};
                for (final day in days) {
                  final mood = getMoodByImagePath(day.moodImagePath);
                  if (mood != null) counts[mood] = (counts[mood] ?? 0) + 1;
                }
                final top = counts.keys.toList()
                  ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
                final valid = days.where((p) => p.value != null);
                return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (valid.length < 2)
                        Text(t.trendEmpty, style: AppTypography.sectionSubtle)
                      else ...[
                        Semantics(
                            label: valid
                                .map((p) =>
                                    '${dates.formatMediumDate(p.date)} ${p.value}/10')
                                .join(', '),
                            child: Row(children: [
                              const SizedBox(
                                  height: 118,
                                  child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text('10'),
                                        Text('5'),
                                        Text('0')
                                      ])),
                              const SizedBox(width: 8),
                              Expanded(
                                  child: CustomPaint(
                                      size: const Size(double.infinity, 102),
                                      painter: _TrendLine(
                                          days.map((p) => p.value).toList())))
                            ])),
                        Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                  child: Text(dates.formatShortMonthDay(start),
                                      style: AppTypography.sectionSubtle)),
                              Flexible(
                                  child: Text(dates.formatShortMonthDay(now),
                                      style: AppTypography.sectionSubtle))
                            ]),
                        if (valid.any((p) => p.summaryScore == null))
                          Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(t.trendEstimate,
                                  style: AppTypography.sectionSubtle))
                      ],
                      if (valid.length >= 2 && top.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Wrap(spacing: 10, runSpacing: 6, children: [
                          Text(t.trendCommon,
                              style: AppTypography.sectionSubtle),
                          for (final mood in top.take(3))
                            Text(
                                '${localizedMoodLabel(context, mood)} × ${counts[mood]}')
                        ])
                      ]
                    ]);
              })
        ]));
  }
}

class _TrendLine extends CustomPainter {
  const _TrendLine(this.values);
  final List<int?> values;
  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()..color = AppColors.border;
    for (final y in [0.0, size.height / 2, size.height]) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final ink = Paint()
      ..color = AppColors.primary
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    Offset? previous;
    for (int i = 0; i < values.length; i++) {
      final value = values[i];
      if (value == null) {
        previous = null;
        continue;
      }
      final point = Offset(i * size.width / (values.length - 1),
          size.height * (1 - value.clamp(0, 10) / 10));
      if (previous != null) canvas.drawLine(previous, point, ink);
      canvas.drawCircle(point, 3.5, ink);
      previous = point;
    }
  }

  @override
  bool shouldRepaint(_TrendLine oldDelegate) => oldDelegate.values != values;
}
