import 'package:mindflow/domain/entities/insight_report.dart';
import 'package:mindflow/presentation/screens/insights/history_report_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindflow/core/di/injection.dart';
import 'package:mindflow/core/services/ai_auth_service.dart';
import 'package:mindflow/l10n/app_localizations.dart';
import 'package:mindflow/presentation/bloc/insight/insight_bloc.dart';
import 'package:mindflow/presentation/bloc/insight/insight_event.dart';
import 'package:mindflow/presentation/bloc/insight/insight_state.dart';
import 'package:mindflow/presentation/bloc/record/record_bloc.dart';
import 'package:mindflow/presentation/bloc/record/record_event.dart';
import 'package:mindflow/presentation/bloc/record/record_state.dart';
import 'package:mindflow/presentation/screens/insights/insights_screen.dart';

void main() {
  setUp(() {
    if (getIt.isRegistered<AIAuthService>()) {
      getIt.unregister<AIAuthService>();
    }
    getIt.registerSingleton<AIAuthService>(_FakeAIAuthService());
  });

  tearDown(() {
    if (getIt.isRegistered<AIAuthService>()) {
      getIt.unregister<AIAuthService>();
    }
  });

  testWidgets('本周和历史共用正文和分享入口，只有本周支持刷新', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.reset);
    final report = InsightReport(
        id: 'a',
        reportType: '每周洞察报告',
        weekRange: '2026-05-11 ~ 2026-05-17',
        createdAt: DateTime(2026, 5, 17),
        emotionOverview: const EmotionOverview(summary: '本周状态平稳'),
        highFrequencyEmotions: const [
          HighFrequencyEmotion(content: '下班途中', time: '周四')
        ],
        patternHypothesis: const PatternHypothesis(
            text: '想要{need}',
            highlightTags: [HighlightTag(key: 'need', value: '休息')]),
        actionSuggestions: const [
          ActionSuggestion(title: '放松', content: '散步')
        ]);
    await tester.pumpWidget(_buildTestable(
        insightBloc: _FakeInsightBloc(InsightState.initial()
            .copyWith(status: InsightStatus.success, currentReport: report))));
    await tester.pumpAndSettle();
    for (final archived in [false, true]) {
      if (archived) {
        Navigator.of(tester.element(find.byType(InsightsScreen))).push(
            MaterialPageRoute<void>(
                builder: (_) => HistoryReportDetailScreen(report: report)));
        await tester.pumpAndSettle();
      }
      expect(find.byTooltip('分享周报'), findsOneWidget);
      expect(find.byTooltip('刷新周报'), archived ? findsNothing : findsOneWidget);
      expect(find.text('本周状态平稳'), findsOneWidget);
      expect(find.text('下班途中'), findsOneWidget);
      expect(find.text('想要休息', findRichText: true), findsOneWidget);
      expect(find.text('散步'), findsOneWidget);
      expect(find.textContaining('仅供参考'), findsOneWidget);
    }
  });

  testWidgets('empty insights state shows only week range and report title',
      (tester) async {
    await tester.pumpWidget(
      _buildTestable(
        insightBloc: _FakeInsightBloc(
          InsightState.initial().copyWith(
            status: InsightStatus.success,
            currentWeekRange: '2026-05-11 ~ 2026-05-17',
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('近 7 天'), findsOneWidget);
    await tester.tap(find.text('近 30 天'));
    await tester.pumpAndSettle();
    expect(find.text('洞察'), findsNothing);
    expect(find.text('5月11日 - 5月17日'), findsOneWidget);
    expect(find.text('本周回顾'), findsOneWidget);
    expect(find.byTooltip('历史周报'), findsOneWidget);
    expect(find.text('每周洞察报告'), findsNothing);
    expect(find.text('周日 20:00 生成本周报告'), findsOneWidget);
  });
}

Widget _buildTestable({required InsightBloc insightBloc}) {
  return MaterialApp(
    locale: const Locale('zh'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: MultiBlocProvider(
      providers: [
        BlocProvider<InsightBloc>.value(value: insightBloc),
        BlocProvider<RecordBloc>.value(value: _FakeRecordBloc()),
      ],
      child: const InsightsScreen(),
    ),
  );
}

class _FakeAIAuthService extends Fake implements AIAuthService {
  @override
  Stream<bool> get authStateStream => const Stream<bool>.empty();
}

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
