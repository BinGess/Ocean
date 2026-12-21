import 'package:mindflow/core/theme/app_typography.dart';
import 'package:mindflow/presentation/widgets/journal_ui.dart';
import 'package:flutter/material.dart';
import 'package:mindflow/core/di/injection.dart';
import 'package:mindflow/core/services/mood_calendar_service.dart';
import 'package:mindflow/core/services/ocean_account_service.dart';
import 'package:mindflow/l10n/app_localizations.dart';
import 'package:mindflow/domain/entities/record.dart';
import 'package:mindflow/domain/usecases/build_recurring_pattern_usecase.dart';
import 'package:mindflow/presentation/screens/record_detail/record_detail_screen.dart';
import 'dart:async';

class LocalHistory<T> extends StatefulWidget {
  const LocalHistory({super.key, required this.load, required this.builder});
  final Future<T> Function(MoodCalendarService) load;
  final Widget Function(T) builder;
  @override
  State<LocalHistory<T>> createState() => _LocalHistoryState<T>();
}

class _LocalHistoryState<T> extends State<LocalHistory<T>> {
  StreamSubscription<void>? updates;
  Future<T>? future;
  void reload() {
    if (getIt.isRegistered<MoodCalendarService>()) {
      future = widget.load(getIt<MoodCalendarService>());
    }
  }

  @override
  void initState() {
    super.initState();
    reload();
    if (getIt.isRegistered<OceanAccountDataRefreshService>()) {
      updates = getIt<OceanAccountDataRefreshService>().changes.listen((_) {
        if (mounted) setState(reload);
      });
    }
  }

  @override
  void dispose() {
    updates?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (future == null) return const SizedBox.shrink();
    return FutureBuilder<T>(
        future: future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: LinearProgressIndicator());
          }
          if (snapshot.hasError) {
            return TextButton(
                onPressed: () => setState(reload),
                child: Text((AppLocalizations.of(context) ??
                        AppLocalizations(const Locale("zh")))
                    .retry));
          }
          return widget.builder(snapshot.requireData);
        });
  }
}

class HistoryList extends StatelessWidget {
  const HistoryList({super.key, required this.tag});
  final PatternTag tag;
  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: AppColors.bgPrimary,
      appBar: journalBar(tag.label),
      body: HistoryEntries(tag: tag));
}

class HistoryEntries extends StatefulWidget {
  const HistoryEntries({super.key, this.day, this.tag, this.afterReturn})
      : assert((day == null) != (tag == null));
  final DateTime? day;
  final PatternTag? tag;
  final VoidCallback? afterReturn;
  @override
  State<HistoryEntries> createState() => _HistoryEntriesState();
}

class _HistoryEntriesState extends State<HistoryEntries> {
  int revision = 0;
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final day = widget.day;
    final dates = MaterialLocalizations.of(context);
    return LocalHistory<List<Record>>(
        key: ValueKey((day, widget.tag, revision)),
        load: (s) async {
          final matches = day != null
              ? [
                  ...await s.records.getRecordsByDateRange(
                      day,
                      DateTime(day.year, day.month, day.day + 1)
                          .subtract(const Duration(microseconds: 1)))
                ]
              : (await s.localHistory())
                  .where((r) => recordTags(r).contains(widget.tag))
                  .toList();
          return matches..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        },
        builder: (entries) {
          if (entries.isEmpty) {
            return Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                    child: Text(
                        day == null ? t.tagHistoryEmpty : t.noDayRecords,
                        style: AppTypography.bodySecondary)));
          }
          return ListView.separated(
              padding: EdgeInsets.fromLTRB(
                  20, 0, 20, MediaQuery.paddingOf(context).bottom + 16),
              shrinkWrap: day != null,
              physics:
                  day != null ? const NeverScrollableScrollPhysics() : null,
              itemCount: entries.length,
              separatorBuilder: (_, __) =>
                  const Divider(height: 1, color: AppColors.divider),
              itemBuilder: (context, i) {
                final r = entries[i];
                final local = r.createdAt.toLocal();
                final time = TimeOfDay.fromDateTime(local).format(context);
                return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(r.transcription,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodyPrimary),
                    subtitle: Text(
                        day == null
                            ? '${dates.formatMediumDate(local)} · $time'
                            : time,
                        style: AppTypography.sectionSubtle),
                    trailing: const Icon(Icons.chevron_right_rounded,
                        size: 20, color: AppColors.textMuted),
                    onTap: () async {
                      await Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => RecordDetailScreen(record: r)));
                      if (!mounted) return;
                      if (widget.afterReturn != null) {
                        widget.afterReturn!();
                      } else {
                        setState(() => revision++);
                      }
                    });
              });
        });
  }
}

class PatternChips extends StatelessWidget {
  const PatternChips(
      {super.key, this.current, this.needs = const [], this.moods = const []});
  final Record? current;
  final List<String> needs, moods;
  @override
  Widget build(BuildContext context) {
    final strings =
        AppLocalizations.of(context) ?? AppLocalizations(const Locale("zh"));
    final labels = current != null
        ? recordTags(current!)
        : {
            for (final label in normalizeTags(needs))
              (label: label, kind: TagKind.need),
            for (final label in normalizeTags(moods))
              (label: label, kind: TagKind.mood)
          };
    if (labels.isEmpty) return const SizedBox.shrink();
    return LocalHistory<List<Record>>(
        load: (s) => s.localHistory(),
        builder: (records) {
          if (current != null &&
              current!.id.isNotEmpty &&
              !records.any((r) => r.id == current!.id)) {
            return const SizedBox.shrink();
          }
          final matches = const BuildRecurringPatternUseCase()(records, labels,
              current: current);
          return Wrap(spacing: 6, children: [
            for (final entry in matches.entries)
              ActionChip(
                  side: BorderSide.none,
                  backgroundColor: AppColors.bgCardSecondary,
                  labelStyle: AppTypography.bodySecondary
                      .copyWith(color: AppColors.primaryDark),
                  label: Text([
                    entry.key.label,
                    (current == null ? strings.totalTag : strings.repeatedTag)
                        .replaceAll('{n}', entry.value.length.toString())
                  ].join(' · ')),
                  onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => HistoryList(tag: entry.key))))
          ]);
        });
  }
}
