import 'package:mindflow/main.dart' show MainNavigation;
import 'package:mindflow/core/services/push_notification_service.dart';
import 'package:mindflow/presentation/screens/sarah/sarah_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindflow/core/di/injection.dart';
import 'package:mindflow/core/services/quote_preloader.dart';
import 'package:mindflow/data/repositories/quotes_repository.dart';
import 'package:mindflow/domain/entities/quote.dart';
import 'package:mindflow/l10n/app_localizations.dart';
import 'package:mindflow/presentation/bloc/audio/audio_bloc.dart';
import 'package:mindflow/presentation/bloc/audio/audio_event.dart';
import 'package:mindflow/presentation/bloc/audio/audio_state.dart';
import 'package:mindflow/presentation/bloc/record/record_bloc.dart';
import 'package:mindflow/presentation/bloc/record/record_event.dart';
import 'package:mindflow/presentation/bloc/record/record_state.dart';
import 'package:mindflow/presentation/screens/home/home_screen.dart';
import 'package:mindflow/core/services/daily_summary_service.dart';
import 'package:mindflow/domain/entities/daily_summary.dart';
import 'package:mindflow/data/datasources/local/hive_database.dart';
import 'package:hive/hive.dart';
import 'package:mindflow/domain/entities/record.dart';
import 'package:mindflow/presentation/bloc/sarah/sarah_bloc.dart';
import 'package:mindflow/presentation/bloc/sarah/sarah_event.dart';
import 'package:mindflow/presentation/bloc/sarah/sarah_state.dart';
import 'package:mindflow/presentation/bloc/insight/insight_bloc.dart';
import 'package:mindflow/presentation/bloc/insight/insight_event.dart';
import 'package:mindflow/presentation/bloc/insight/insight_state.dart';

void main() {
  late _Letters letters;
  setUp(() {
    letters = _Letters();
    getIt.registerSingleton<PushNotificationService>(_Push());
    getIt.registerSingleton<QuotePreloader>(_FakeQuotePreloader([]));
    getIt.registerSingleton<HiveDatabase>(
        HiveDatabase()..settingsBox = _Settings());
    getIt.registerSingleton<DailySummaryService>(_Summary());
  });
  tearDown(() => getIt.reset());

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(MultiBlocProvider(providers: [
      BlocProvider<AudioBloc>.value(value: _FakeAudioBloc()),
      BlocProvider<InsightBloc>.value(
          value: _FakeInsightBloc(InsightState.initial())),
      BlocProvider<RecordBloc>.value(value: _Records()),
      BlocProvider<SarahBloc>.value(value: letters),
    ], child: const MainNavigation())));
    await tester.pump();
  }

  Future<void> select(WidgetTester tester, String tab) async {
    await tester.tap(find.text(tab));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
  }

  testWidgets('首页切到记录，旧页面不能遮住记录，连续切换仍可操作', (tester) async {
    await open(tester);
    expect(find.byType(HomeScreen), findsOneWidget);
    for (final tab in ['瞬记', 'Sarah', '我的']) {
      await select(tester, tab);
      await select(tester, '记录');
      expect(find.byType(HomeScreen), findsNothing);
      expect(find.byType(SarahScreen), findsNothing);
      expect(find.text('Test entry').hitTestable(), findsOneWidget);
    }
    await tester.tap(find.byTooltip('月历'));
    await tester.pumpAndSettle();
    expect(find.text('月历'), findsOneWidget);
  });
  testWidgets('首次打开 Sarah 只请求一次，切回后可刷新', (tester) async {
    await open(tester);
    expect(letters.requests, 0);
    await select(tester, 'Sarah');
    expect(letters.requests, 1);
    await select(tester, 'Sarah');
    expect(letters.requests, 1);
    expect(find.text('暂无来信'), findsOneWidget);
    await select(tester, '记录');
    await select(tester, 'Sarah');
    expect(letters.requests, 2);
    expect(find.text('From Sarah'), findsOneWidget);
  });
}

class _Push extends Fake implements PushNotificationService {
  @override
  Stream<PushNotificationTapEvent> get onNotificationTap =>
      const Stream.empty();
  @override
  PushNotificationTapEvent? pending;
  @override
  Future<void> clearBadge() async {}
  @override
  Future<bool> authorize() async => true;
}

class _Letters extends Fake implements SarahBloc {
  int requests = 0;
  @override
  SarahState get state =>
      const SarahState(status: SarahStatus.success, letters: []);
  @override
  Stream<SarahState> get stream => const Stream.empty();
  @override
  void add(SarahEvent event) {
    if (event is SarahLoadRequested) requests++;
  }
}

class _Settings extends Fake implements Box<dynamic> {
  @override
  dynamic get(dynamic key, {dynamic defaultValue}) => defaultValue;
  @override
  Iterable<dynamic> get keys => const [];
}

class _Summary extends Fake implements DailySummaryService {
  @override
  Stream<DailySummaryUpdate> get summaryUpdates => const Stream.empty();
  @override
  DailySummary? getDailySummary(DateTime date) => null;
  @override
  bool needsRegeneration(DateTime date, int count) => false;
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

class _FakeInsightBloc extends Fake implements InsightBloc {
  _FakeInsightBloc(this._state);

  final InsightState _state;

  @override
  InsightState get state => _state;

  @override
  Stream<InsightState> get stream => const Stream<InsightState>.empty();

  @override
  void add(InsightEvent event) {}

  @override
  Future<void> close() async {}
}

class _FakeQuotePreloader extends QuotePreloader {
  _FakeQuotePreloader(this._quotes)
      : super(quotesRepository: _FakeQuotesRepository());

  final List<Quote> _quotes;

  @override
  Future<void> preload() async {}

  @override
  List<Quote> getCachedQuotes() => _quotes;
}

class _FakeQuotesRepository extends Fake implements QuotesRepository {}

class _FakeAudioBloc extends Fake implements AudioBloc {
  @override
  AudioState get state => AudioState.initial().copyWith(hasPermission: true);

  @override
  Stream<AudioState> get stream => const Stream<AudioState>.empty();

  @override
  void add(AudioEvent event) {}

  @override
  Future<void> close() async {}
}
