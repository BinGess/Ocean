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
import 'package:mindflow/presentation/screens/records/mood_calendar_screen.dart';
import 'package:mindflow/presentation/widgets/quote_card.dart';
import 'package:mindflow/presentation/widgets/quote_display.dart';
import 'package:mindflow/presentation/widgets/sarah_avatar.dart';

void main() {
  setUp(() {
    if (getIt.isRegistered<QuotePreloader>()) {
      getIt.unregister<QuotePreloader>();
    }
  });

  tearDown(() {
    if (getIt.isRegistered<QuotePreloader>()) {
      getIt.unregister<QuotePreloader>();
    }
  });

  testWidgets('home quote carousel follows the selected English locale',
      (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    getIt.registerSingleton<QuotePreloader>(
      _FakeQuotePreloader([
        _quote(
          content: '先写一行，今天就不算白过。',
          contentEn: 'One line down - today already counts.',
        ),
      ]),
    );

    await tester.pumpWidget(
      _buildHomeTestable(locale: const Locale('en')),
    );
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('One line down'), findsWidgets);
    tester.view.physicalSize = const Size(375, 667);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('先写一行'), findsNothing);
  });

  testWidgets(
      'compact home keeps voice entry visible and respects reduced motion',
      (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    getIt.registerSingleton<QuotePreloader>(_FakeQuotePreloader([
      _quote(content: '先写一行。', contentEn: 'Start here.'),
      _quote(content: '慢慢来。', contentEn: 'Take your time.'),
    ]));
    await tester.pumpWidget(
        _buildHomeTestable(locale: const Locale('zh'), compactReader: true));
    await tester.pump();
    await tester.pump(const Duration(seconds: 8));
    expect(find.text('先写一行。'), findsOneWidget);
    expect(find.byIcon(Icons.mic_rounded).hitTestable(), findsOneWidget);
    await tester.ensureVisible(find.text('先写一行。'));
    await tester.pump();
    await tester.tap(find.text('先写一行。'));
    await tester.pumpAndSettle();
    expect(find.text('慢慢来。'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('automatic and repeated manual changes never stack quote text',
      (tester) async {
    const quotes = ['第一句。', '第二句。', '第三句。', '第四句。'];
    getIt.registerSingleton<QuotePreloader>(_FakeQuotePreloader(
        quotes.map((text) => _quote(content: text, contentEn: text)).toList()));
    await tester.pumpWidget(_buildHomeTestable(locale: const Locale('zh')));
    await tester.pump();
    await tester.pump();
    final quoteNodes =
        find.byWidgetPredicate((w) => w is Text && quotes.contains(w.data));
    Future<void> sample(int steps) async {
      for (int i = 0; i < steps; i++) {
        await tester.pump(const Duration(milliseconds: 15));
        expect(quoteNodes, findsOneWidget);
      }
    }

    expect(find.text(quotes.first), findsOneWidget);
    await tester.pump(const Duration(seconds: 7));
    await sample(18);
    expect(find.text(quotes[1]), findsOneWidget);
    for (int i = 0; i < 2; i++) {
      await tester.tap(find.byIcon(Icons.format_quote_rounded));
      await sample(2);
    }
    await sample(20);
    expect(find.text(quotes.last), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('quote card follows the selected English locale', (tester) async {
    await tester.pumpWidget(
      _buildQuoteCardTestable(
        locale: const Locale('en'),
        quote: _quote(
          content: '观察当下，不做评判。',
          contentEn: 'Observe the moment without judgment.',
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Observe the moment without judgment.'), findsOneWidget);
    expect(find.text('观察当下，不做评判。'), findsNothing);
    expect(find.text('Mindfulness'), findsOneWidget);
    expect(find.text('Tap to switch'), findsOneWidget);
  });

  testWidgets('quote empty state follows the selected English locale',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(
          body: QuoteDisplay(quotes: []),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('No quote data yet'), findsOneWidget);
    expect(find.text('暂无文案数据'), findsNothing);
  });

  testWidgets('tapping today in home week strip opens MoodCalendarScreen',
      (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    getIt.registerSingleton<QuotePreloader>(
      _FakeQuotePreloader([
        _quote(
          content: '先写一行。',
          contentEn: 'Start here.',
        ),
      ]),
    );

    await tester.pumpWidget(_buildHomeTestable(locale: const Locale('zh')));
    await tester.pump(); // The visible lake keeps animating.

    final todayDay = DateTime.now().day.toString();
    await tester.tap(find.text(todayDay).first);
    await tester.pumpAndSettle();

    expect(find.byType(MoodCalendarScreen), findsOneWidget);
  });

  testWidgets(
      'home integrates Sarah avatar, greeting, and quote into one unified block below week strip',
      (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    getIt.registerSingleton<QuotePreloader>(
      _FakeQuotePreloader([
        _quote(
          content: '敢面对自己，本身就很酷。',
          contentEn: 'Facing yourself is already brave.',
        ),
      ]),
    );

    await tester.pumpWidget(_buildHomeTestable(locale: const Locale('zh')));
    await tester.pump();
    await tester.pump();

    expect(find.byType(SarahAvatar), findsOneWidget);
    expect(find.text('Sarah 想对你说'), findsNothing);
    expect(find.textContaining('慢慢跟我说'), findsNothing);
    expect(find.text('敢面对自己，本身就很酷。'), findsOneWidget);

    final todayDay = DateTime.now().day.toString();
    final weekTop = tester.getTopLeft(find.text(todayDay).first).dy;
    final avatarTop = tester.getTopLeft(find.byType(SarahAvatar)).dy;
    expect(avatarTop, greaterThan(weekTop));
  });
}

Widget _buildHomeTestable(
    {required Locale locale, bool compactReader = false}) {
  return MaterialApp(
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: MultiBlocProvider(
      providers: [
        BlocProvider<AudioBloc>.value(value: _FakeAudioBloc()),
        BlocProvider<RecordBloc>.value(value: _FakeRecordBloc()),
      ],
      child: compactReader
          ? const MediaQuery(
              data: MediaQueryData(
                  disableAnimations: true, textScaler: TextScaler.linear(1.6)),
              child: HomeScreen())
          : const HomeScreen(),
    ),
  );
}

Widget _buildQuoteCardTestable({
  required Locale locale,
  required Quote quote,
}) {
  return MaterialApp(
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: Scaffold(
      body: QuoteCard(
        quote: quote,
        onNext: () {},
      ),
    ),
  );
}

Quote _quote({
  required String content,
  required String contentEn,
}) {
  return Quote(
    id: 'test-quote',
    content: content,
    contentEn: contentEn,
    author: 'MindFlow',
    category: QuoteCategory.mindfulness,
    targetMoods: const [],
    timeContext: TimeContext.anytime,
    weight: 1,
    createdAt: DateTime.utc(2026, 1, 1),
  );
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

class _FakeRecordBloc extends Fake implements RecordBloc {
  @override
  RecordState get state => RecordState.initial();

  @override
  Stream<RecordState> get stream => const Stream<RecordState>.empty();

  @override
  void add(RecordEvent event) {}

  @override
  Future<void> close() async {}
}
