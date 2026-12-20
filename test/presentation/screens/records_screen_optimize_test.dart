import 'dart:async';
import 'package:mindflow/core/services/ai_auth_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mindflow/l10n/app_localizations.dart';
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
    testWidgets('summary AI disclosure $score', (tester) async {
      final db = HiveDatabase()..settingsBox = _Settings();
      await tester.pumpWidget(_app(BlocProvider<RecordBloc>.value(
          value: _Records(),
          child: RecordsScreen(
              database: db, dailySummaryService: _Summary(score)))));
      await tester.pumpAndSettle();
      expect(find.textContaining('内容由 AI 生成'),
          score == null ? findsNothing : findsOneWidget);
    });
  }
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

  test('empty records guidance gives enough context and action cues', () {
    expect(emptyRecordsGuidanceItems, hasLength(greaterThanOrEqualTo(3)));
    expect(emptyRecordsGuidanceItems.join('\n'), contains('登录'));
    expect(emptyRecordsGuidanceItems.join('\n'), contains('服务端'));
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
