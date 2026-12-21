import 'package:mindflow/presentation/widgets/journal_ui.dart';
import 'package:flutter/material.dart';
import 'package:mindflow/core/theme/app_motion.dart';
import 'package:mindflow/domain/entities/daily_mood_point.dart';
import 'package:mindflow/presentation/screens/records/local_history.dart';
import 'package:mindflow/l10n/app_localizations.dart';
import 'package:mindflow/core/theme/app_typography.dart';
import 'package:mindflow/presentation/widgets/daily_mood_picker.dart';

class MoodCalendarScreen extends StatefulWidget {
  const MoodCalendarScreen({super.key, this.initialDate});
  final DateTime? initialDate;
  @override
  State<MoodCalendarScreen> createState() => _MoodCalendarScreenState();
}

class _MoodCalendarScreenState extends State<MoodCalendarScreen> {
  late DateTime month;
  DateTime? selected;
  int revision = 0;
  final _dayHeader = GlobalKey();

  void _selectDay(DateTime date) {
    if (selected != date) AppHaptics.selection();
    setState(() => selected = date);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final header = _dayHeader.currentContext;
      if (header == null) return;
      final box = header.findRenderObject() as RenderBox?;
      if (box != null &&
          box.localToGlobal(Offset.zero).dy >
              MediaQuery.sizeOf(header).height - 132) {
        Scrollable.ensureVisible(header,
            alignment: .65,
            duration: AppMotion.of(header, AppMotion.medium),
            curve: AppMotion.decelerate);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    final base = widget.initialDate != null
        ? DateUtils.dateOnly(widget.initialDate!)
        : DateUtils.dateOnly(DateTime.now());
    month = DateTime(base.year, base.month);
    if (widget.initialDate != null) {
      selected = base;
    }
  }

  void move(int amount) {
    AppHaptics.selection();
    setState(() {
      month = DateTime(month.year, month.month + amount);
      selected = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final dates = MaterialLocalizations.of(context);
    final today = DateUtils.dateOnly(DateTime.now());
    final offset = DateUtils.firstDayOffset(month.year, month.month, dates);
    final count = DateUtils.getDaysInMonth(month.year, month.month);
    return Scaffold(
        backgroundColor: AppColors.bgPrimary,
        appBar: journalBar(t.calendarTitle),
        body: SafeArea(
            child: Column(children: [
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(children: [
                IconButton(
                    tooltip: dates.previousMonthTooltip,
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () => move(-1)),
                Expanded(
                    child: Text(dates.formatMonthYear(month),
                        style: AppTypography.modalTitle,
                        textAlign: TextAlign.center)),
                IconButton(
                    tooltip: dates.nextMonthTooltip,
                    icon: const Icon(Icons.chevron_right),
                    onPressed: DateUtils.isSameMonth(month, today)
                        ? null
                        : () => move(1)),
              ])),
          Expanded(
              child: ListView(key: ValueKey(month), children: [
            Padding(
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  for (int i = 0; i < 7; i++)
                    Expanded(
                        child: Center(
                            child: Text(
                                dates.narrowWeekdays[
                                    (dates.firstDayOfWeekIndex + i) % 7],
                                style: AppTypography.sectionSubtle))),
                ])),
            LocalHistory<List<DailyMoodPoint>>(
                key: ValueKey((month, revision)),
                load: (s) => s.load(month, count),
                builder: (days) {
                  final hasMarkers = days
                      .any((d) => d.recordCount > 0 || d.moodImagePath != null);
                  final active = selected ??
                      days
                          .where((d) =>
                              d.recordCount > 0 && !d.date.isAfter(today))
                          .lastOrNull
                          ?.date ??
                      (DateUtils.isSameMonth(month, today) ? today : month);
                  return Column(children: [
                    GridView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        primary: false,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: offset + days.length,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 7,
                            mainAxisExtent:
                                MediaQuery.textScalerOf(context).scale(16) +
                                    (hasMarkers ? 46 : 32)),
                        itemBuilder: (context, index) {
                          if (index < offset) return const SizedBox.shrink();
                          final point = days[index - offset];
                          final date = point.date;
                          final enabled = !date.isAfter(today);
                          final mood = getMoodByImagePath(point.moodImagePath);
                          return Material(
                              color: date == active
                                  ? AppColors.primary.withValues(alpha: 0.13)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(16),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                  onTap:
                                      enabled ? () => _selectDay(date) : null,
                                  child: Semantics(
                                      selected: date == active,
                                      button: true,
                                      child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Text(date.day.toString(),
                                                semanticsLabel:
                                                    dates.formatFullDate(date),
                                                style: AppTypography
                                                    .menuSubtitle
                                                    .copyWith(
                                                        fontWeight:
                                                            date == active ||
                                                                    date ==
                                                                        today
                                                                ? FontWeight
                                                                    .w700
                                                                : FontWeight
                                                                    .w500,
                                                        color: !enabled
                                                            ? AppColors
                                                                .textTertiary
                                                                .withValues(
                                                                    alpha: 0.42)
                                                            : date == today ||
                                                                    date ==
                                                                        active
                                                                ? AppColors
                                                                    .primaryDark
                                                                : AppColors
                                                                    .warmInk)),
                                            if (hasMarkers) ...[
                                              const SizedBox(height: 4),
                                              SizedBox(
                                                  height: 24,
                                                  child: !enabled
                                                      ? null
                                                      : mood != null
                                                          ? Semantics(
                                                              label:
                                                                  localizedMoodLabel(
                                                                      context,
                                                                      mood),
                                                              child: MoodIcon(
                                                                  mood: mood,
                                                                  size: 24))
                                                          : point.recordCount >
                                                                  0
                                                              ? const Icon(
                                                                  Icons.circle,
                                                                  size: 6,
                                                                  color: AppColors
                                                                      .primary)
                                                              : null),
                                            ],
                                          ]))));
                        }),
                    const Divider(
                        indent: 20,
                        endIndent: 20,
                        height: 24,
                        color: AppColors.divider),
                    Align(
                        key: _dayHeader,
                        alignment: Alignment.centerLeft,
                        child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Text(dates.formatMediumDate(active),
                                style: AppTypography.sectionTitle))),
                    ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 104),
                        child: HistoryEntries(
                            day: active,
                            afterReturn: () => setState(() => revision++))),
                  ]);
                }),
          ]))
        ])));
  }
}
