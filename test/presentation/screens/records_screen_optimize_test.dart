import 'dart:async';
import 'package:mindflow/domain/repositories/record_repository.dart';
import 'package:mindflow/core/services/ai_auth_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mindflow/core/services/mood_calendar_service.dart';
import 'package:mindflow/l10n/app_localizations.dart';
import 'package:mindflow/presentation/screens/records/mood_calendar_screen.dart';
import 'package:mindflow/presentation/widgets/insights/mood_trend_section.dart';
import 'package:mindflow/domain/entities/daily_mood_point.dart';
import 'package:mindflow/core/di/injection.dart';
import 'package:mindflow/presentation/bloc/record/record_bloc.dart';
import 'package:mindflow/presentation/bloc/record/record_event.dart';
import 'package:mindflow/presentation/bloc/record/record_state.dart';
import 'package:mindflow/core/services/daily_summary_service.dart';
import 'package:mindflow/domain/entities/daily_summary.dart';
import 'package:mindflow/data/datasources/local/hive_database.dart';
import 'package:hive/hive.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindflow/domain/entities/record.dart';
import 'package:mindflow/presentation/screens/records/records_screen.dart';

class _Days extends Fake implements MoodCalendarService {
  int window = 0;
  @override
  final records = _DailyRecords();
  @override
  Future<List<DailyMoodPoint>> load(DateTime start, int days) async {
    window = days;
    return List.generate(
        days,
        (i) => DailyMoodPoint(DateTime(start.year, start.month, start.day + i),
            summaryScore: i == 0 ? 7 : null));
  }
}

class _DailyRecords extends Fake implements RecordRepository {
  @override
  Future<List<Record>> getRecordsByDateRange(
          DateTime start, DateTime end) async =>
      [
        QuickNoteFactory.quickNote(
            id: 'a', transcription: '日记 ${start.day}', createdAt: start),
      ];
}

class _NoRecords extends _Records {
  @override
  RecordState get state =>
      const RecordState(status: RecordStatus.success, records: []);
}

class _Settings extends Fake implements Box<dynamic> {
  @override
  dynamic get(dynamic key, {dynamic defaultValue}) => defaultValue;
  @override
  Iterable<dynamic> get keys => const [];
}

class _Summary extends Fake implements DailySummaryService {
  _Summary(this.score);
  final int? score;
  @override
  Stream<DailySummaryUpdate> get summaryUpdates => const Stream.empty();
  @override
  DailySummary? getDailySummary(DateTime date) => score == null
      ? null
      : DailySummary(
          date: date,
          moodWord: 'Calm',
          oneSentence: 'Good day',
          score: score!,
          recordCount: 2,
          generatedAt: date);
  @override
  bool needsRegeneration(DateTime date, int count) => false;
}

class _Consent extends Fake implements AIAuthService {
  final changes = StreamController<bool>.broadcast();
  @override
  Stream<bool> get authStateStream => changes.stream;
}

class _PendingSummary extends _Summary {
  _PendingSummary() : super(null);
  final calls = <DateTime>[];
  @override
  bool needsRegeneration(DateTime date, int count) => true;
  @override
  void generateDailySummaryDebounced(DateTime date, List<Record> records,
      {void Function(DailySummary?)? onComplete}) {
    calls.add(date);
    onComplete?.call(null);
  }
}

class _Records extends Fake implements RecordBloc {
  @override
  RecordState get state => RecordState(status: RecordStatus.success, records: [
        QuickNoteFactory.quickNote(
            id: 'day', transcription: 'Test entry', createdAt: DateTime.now())
      ]);
  @override
  Stream<RecordState> get stream => const Stream.empty();
  @override
  void add(RecordEvent event) {}
}

Widget _app(Widget body) => MaterialApp(
    locale: const Locale('zh'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates
    ],
    home: body);

void main() {
  testWidgets('grant retries today with unchanged record signature',
      (tester) async {
    final auth = _Consent();
    getIt.registerSingleton<AIAuthService>(auth);
    addTearDown(() => getIt.unregister<AIAuthService>());
    addTearDown(auth.changes.close);
    final summaries = _PendingSummary();
    final db = HiveDatabase()..settingsBox = _Settings();
    await tester.pumpWidget(_app(BlocProvider<RecordBloc>.value(
        value: _Records(),
        child: RecordsScreen(database: db, dailySummaryService: summaries))));
    await tester.pumpAndSettle();
    expect(summaries.calls, hasLength(1));
    auth.changes.add(false);
    await tester.pumpAndSettle();
    expect(summaries.calls, hasLength(1));
    auth.changes.add(true);
    await tester.pumpAndSettle();
    expect(summaries.calls,
        [summaries.calls.first, DateUtils.dateOnly(DateTime.now())]);
  });
  for (final score in [null, 0, 7]) {
    testWidgets('summary score visibility $score', (tester) async {
      final db = HiveDatabase()..settingsBox = _Settings();
      await tester.pumpWidget(_app(BlocProvider<RecordBloc>.value(
          value: _Records(),
          child: RecordsScreen(
              database: db, dailySummaryService: _Summary(score)))));
      await tester.pumpAndSettle();
      expect(find.textContaining('仅供参考'),
          score == null ? findsNothing : findsOneWidget);
      expect(find.text('Good day'), score == null ? findsNothing : findsOneWidget);
      expect(find.textContaining('情绪指数'),
          score == null ? findsNothing : findsOneWidget);
      if (score != null) expect(find.text('情绪指数 $score/10'), findsOneWidget);
      expect(find.byTooltip('本周回顾'), findsOneWidget);
      await tester.tap(find.byTooltip('月历'));
      await tester.pumpAndSettle();
      expect(find.byType(MoodCalendarScreen), findsOneWidget);
    });
  }
  testWidgets('7 and 30 day windows preserve empty state for gaps',
      (tester) async {
    final service = _Days();
    getIt.registerSingleton<MoodCalendarService>(service);
    addTearDown(() => getIt.unregister<MoodCalendarService>());
    await tester.pumpWidget(_app(const Scaffold(body: MoodTrendSection())));
    await tester.pumpAndSettle();
    expect(service.window, 7);
    expect(find.textContaining('再记录几天'), findsOneWidget);
    await tester.tap(find.text('近 30 天'));
    await tester.pumpAndSettle();
    expect(service.window, 30);
  });
  test('buildDailySummarySyncSignature is stable for equivalent grouped data',
      () {
    final baseTime = DateTime(2026, 3, 22, 10, 30);
    final groupedRecords = <DateTime, List<Record>>{
      DateTime(2026, 3, 22): [
        _record(
          id: 'b',
          createdAt: baseTime.add(const Duration(minutes: 30)),
          updatedAt: baseTime.add(const Duration(minutes: 31)),
        ),
        _record(
          id: 'a',
          createdAt: baseTime,
          updatedAt: baseTime.add(const Duration(minutes: 2)),
        ),
      ],
    };

    final reorderedGroupedRecords = <DateTime, List<Record>>{
      DateTime(2026, 3, 22): [
        _record(
          id: 'a',
          createdAt: baseTime,
          updatedAt: baseTime.add(const Duration(minutes: 2)),
        ),
        _record(
          id: 'b',
          createdAt: baseTime.add(const Duration(minutes: 30)),
          updatedAt: baseTime.add(const Duration(minutes: 31)),
        ),
      ],
    };

    expect(
      buildDailySummarySyncSignature(groupedRecords),
      buildDailySummarySyncSignature(reorderedGroupedRecords),
    );
  });

  test('buildDailySummarySyncSignature changes when record payload changes',
      () {
    final baseTime = DateTime(2026, 3, 22, 10, 30);
    final initialGroupedRecords = <DateTime, List<Record>>{
      DateTime(2026, 3, 22): [
        _record(
          id: 'a',
          createdAt: baseTime,
          updatedAt: baseTime.add(const Duration(minutes: 2)),
        ),
      ],
    };
    final updatedGroupedRecords = <DateTime, List<Record>>{
      DateTime(2026, 3, 22): [
        _record(
          id: 'a',
          createdAt: baseTime,
          updatedAt: baseTime.add(const Duration(minutes: 3)),
        ),
      ],
    };

    expect(
      buildDailySummarySyncSignature(initialGroupedRecords),
      isNot(buildDailySummarySyncSignature(updatedGroupedRecords)),
    );
  });

  test('buildDailySummarySyncSignature marks empty state explicitly', () {
    expect(buildDailySummarySyncSignature(const {}), 'empty');
  });

  testWidgets('empty records has one working entry action without tips',
      (tester) async {
    var tapped = false;
    await tester.pumpWidget(_app(BlocProvider<RecordBloc>.value(
        value: _NoRecords(),
        child: RecordsScreen(
            database: HiveDatabase()..settingsBox = _Settings(),
            dailySummaryService: _Summary(null),
            onCreate: () => tapped = true))));
    await tester.pumpAndSettle();
    expect(find.text('暂无记录'), findsOneWidget);
    expect(find.textContaining('服务端'), findsNothing);
    await tester.tap(find.text('记一笔'));
    expect(tapped, isTrue);
  });

  testWidgets('calendar selects a day inline and can switch months',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 480);
    addTearDown(tester.view.reset);
    final service = _Days();
    getIt.registerSingleton<MoodCalendarService>(service);
    addTearDown(() => getIt.unregister<MoodCalendarService>());
    await tester.pumpWidget(_app(const MoodCalendarScreen()));
    await tester.pumpAndSettle();
    final dates = MaterialLocalizations.of(
        tester.element(find.byType(MoodCalendarScreen)));
    await tester.tap(find.byTooltip(dates.previousMonthTooltip));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2'));
    await tester.pumpAndSettle();
    expect(find.text('日记 2').hitTestable(), findsOneWidget);
    expect(find.byType(MoodCalendarScreen), findsOneWidget);
    expect(
        find.byTooltip(dates.nextMonthTooltip).hitTestable(), findsOneWidget);
    await tester.tap(find.byTooltip(dates.nextMonthTooltip));
    await tester.pumpAndSettle();
    expect(find.text(dates.formatMonthYear(DateTime.now())), findsOneWidget);
  });
}

Record _record({
  required String id,
  required DateTime createdAt,
  required DateTime updatedAt,
}) {
  return Record(
    id: id,
    type: RecordType.quickNote,
    transcription: 'record-$id',
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}
