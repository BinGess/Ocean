import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindflow/core/di/injection.dart';
import 'package:mindflow/core/network/ocean_api_client.dart';
import 'package:mindflow/core/services/ai_auth_service.dart';
import 'package:mindflow/core/services/daily_summary_service.dart';
import 'package:mindflow/core/services/sarah_companion_service.dart';
import 'package:mindflow/domain/entities/insight_report.dart';
import 'package:mindflow/domain/entities/nvc_analysis.dart';
import 'package:mindflow/domain/entities/record.dart';
import 'package:mindflow/domain/entities/weekly_insight.dart';
import 'package:mindflow/domain/repositories/ai_repository.dart';
import 'package:mindflow/domain/repositories/record_repository.dart';
import 'package:mindflow/domain/usecases/create_quick_note_usecase.dart';
import 'package:mindflow/domain/usecases/get_records_usecase.dart';
import 'package:mindflow/domain/usecases/update_record_usecase.dart';
import 'package:mindflow/l10n/app_localizations.dart';
import 'package:mindflow/presentation/bloc/record/record_bloc.dart';
import 'package:mindflow/presentation/screens/record_detail/record_detail_screen.dart';
import 'package:mindflow/presentation/widgets/nvc_analyzing_modal.dart';
import 'package:mindflow/presentation/widgets/sarah_avatar.dart';

class _ComfortApi extends Fake implements OceanApiClient {
  final requests = <Map<String, dynamic>>[];

  @override
  Future<Map<String, dynamic>> postAI(String path, Map<String, dynamic> body,
      Future<bool> Function() authorized) async {
    requests.add(body);
    return {'reply': requests.length == 1 ? '你最怕他们怎么看你？' : '这三周辛苦了。'};
  }
}

void main() {
  RecordBloc buildBloc(_PendingAIRepository aiRepository,
      [_FakeRecordRepository? repo]) {
    final repository = repo ?? _FakeRecordRepository();
    return RecordBloc(
      createQuickNoteUseCase: CreateQuickNoteUseCase(
        recordRepository: repository,
        aiRepository: aiRepository,
      ),
      getRecordsUseCase: GetRecordsUseCase(recordRepository: repository),
      updateRecordUseCase: UpdateRecordUseCase(recordRepository: repository),
      recordRepository: repository,
      aiRepository: aiRepository,
      aiAuthService: _AuthorizedAIAuthService(),
      dailySummaryService: _FakeDailySummaryService(),
    );
  }

  testWidgets('Sarah action on unanalyzed text detail opens Sarah reading modal',
      (tester) async {
    final aiRepository = _PendingAIRepository();
    final bloc = buildBloc(aiRepository);

    addTearDown(() async {
      aiRepository.complete();
      await bloc.close();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider<RecordBloc>.value(
          value: bloc,
          child: RecordDetailScreen(
            record: Record(
              id: 'text-record',
              type: RecordType.quickNote,
              transcription: '今天只是保存了一段纯文本。',
              createdAt: DateTime(2026, 3, 22, 10, 30),
              updatedAt: DateTime(2026, 3, 22, 10, 30),
              processingMode: ProcessingMode.onlyRecord,
            ),
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.play_circle), findsNothing);
    expect(find.byType(SarahAvatar), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('record-detail-ask-sarah-button')),
    );
    await tester.pump();

    expect(find.byType(NVCAnalyzingModal), findsOneWidget);

    aiRepository.complete();
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
      'legacy analyzed record expands 4 NVC cards truthfully without fabricating fake comfort',
      (tester) async {
    final aiRepository = _PendingAIRepository();
    final bloc = buildBloc(aiRepository);

    addTearDown(() async {
      aiRepository.complete();
      await bloc.close();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider<RecordBloc>.value(
          value: bloc,
          child: RecordDetailScreen(
            record: Record(
              id: 'legacy-nvc-record',
              type: RecordType.quickNote,
              transcription: '我今天很想把事情做好，但一直担心不够好。',
              createdAt: DateTime(2026, 3, 22, 10, 30),
              updatedAt: DateTime(2026, 3, 22, 10, 30),
              processingMode: ProcessingMode.withNVC,
              nvc: NVCAnalysis(
                observation: '记录了对表现的担心',
                feelings: const [
                  Feeling(feeling: '焦虑', intensity: IntensityLevel.high),
                ],
                needs: const [
                  Need(need: '肯定', reason: '希望确认自己的努力有价值'),
                ],
                request: '1. 先承认自己的努力；2. 给自己十分钟的休息时间。',
                recommendedMethod: 'selfCompassion',
                analyzedAt: DateTime(2026, 3, 22, 10, 31),
              ),
            ),
          ),
        ),
      ),
    );

    expect(
      find.byKey(const ValueKey('sarah-legacy-reread-banner')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('sarah-layer-comfort')), findsNothing);
    expect(find.byType(SarahAvatar), findsOneWidget);
    expect(find.text('Observations'), findsOneWidget);
    expect(find.text('Pro'), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline), findsWidgets);
  });

  testWidgets(
      'Sarah 2.0 record renders 4-layer stream, single avatar, and bounded 2-round comfort',
      (tester) async {
    final api = _ComfortApi();
    getIt.registerSingleton<SarahCompanionService>(SarahCompanionService(
      oceanApi: api,
      authService: _AuthorizedAIAuthService(),
    ));
    addTearDown(() => getIt.unregister<SarahCompanionService>());
    final aiRepository = _PendingAIRepository();
    final bloc = buildBloc(aiRepository);

    addTearDown(() async {
      aiRepository.complete();
      await bloc.close();
    });

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: BlocProvider<RecordBloc>.value(
          value: bloc,
          child: RecordDetailScreen(
            record: Record(
              id: 'sarah-v2-record',
              type: RecordType.quickNote,
              transcription: '今天方案评审被反复质疑，回到家还是觉得胸口发闷。',
              createdAt: DateTime(2026, 6, 10, 21, 15),
              updatedAt: DateTime(2026, 6, 10, 21, 15),
              processingMode: ProcessingMode.withNVC,
              nvc: NVCAnalysis(
                observation: '方案评审被反复追问细节',
                feelings: const [
                  Feeling(feeling: '委屈', intensity: IntensityLevel.high),
                ],
                needs: const [
                  Need(need: '认可', reason: '希望心血被看见'),
                ],
                comfort: '准备了那么久却被连着追问，胸口发闷太正常了，先让我陪你喘口气。',
                narrative: '听下来，在方案评审被反复质疑后，你心里涌起了委屈，其实你只是很渴望心血获得认可。',
                recommendedMethod: 'selfCompassion',
                analyzedAt: DateTime(2026, 6, 10, 21, 16),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 单屏唯一 Sarah 插画铁律
    expect(find.byType(SarahAvatar), findsOneWidget);
    expect(find.byKey(const ValueKey('sarah-layer-comfort')), findsOneWidget);
    expect(find.byKey(const ValueKey('sarah-layer-narrative')), findsOneWidget);
    expect(
        find.byKey(const ValueKey('sarah-layer-perspectives')), findsOneWidget);
    expect(find.textContaining('仅供参考'), findsOneWidget);

    // 默认折叠四项拆解，点击可展开
    expect(find.text('事实观察'), findsNothing);
    final nvcToggle = find.byKey(const ValueKey('sarah-toggle-nvc-details'));
    await tester.ensureVisible(nvcToggle);
    await tester.pumpAndSettle();
    await tester.tap(nvcToggle);
    await tester.pumpAndSettle();
    expect(find.text('事实观察'), findsOneWidget);

    // 第 ④ 层：轻量安慰追问最多 2 轮即温和收束
    final followUpToggle =
        find.byKey(const ValueKey('sarah-followup-toggle-button'));
    await tester.ensureVisible(followUpToggle);
    await tester.pumpAndSettle();
    await tester.tap(followUpToggle);
    await tester.pumpAndSettle();

    final followUpInput = find.byKey(const ValueKey('sarah-followup-input'));
    final followUpSend =
        find.byKey(const ValueKey('sarah-followup-send-button'));
    await tester.ensureVisible(followUpInput);
    await tester.pumpAndSettle();
    await tester.enterText(
      followUpInput,
      '我总是害怕别人觉得我能力不行',
    );
    await tester.ensureVisible(followUpSend);
    await tester.tap(followUpSend);
    await tester.pumpAndSettle();
    expect(followUpInput, findsOneWidget);
    final first = api.requests.single;
    expect(first['round'], 1);
    expect(first.containsKey('previousExchange'), isFalse);
    expect(first['initialResponse'], {
      'comfort': '准备了那么久却被连着追问，胸口发闷太正常了，先让我陪你喘口气。',
      'narrative': '听下来，在方案评审被反复质疑后，你心里涌起了委屈，其实你只是很渴望心血获得认可。',
    });
    expect(find.text('你最怕他们怎么看你？'), findsOneWidget);

    await tester.enterText(
      followUpInput,
      '其实我已经连续加班三周了',
    );
    await tester.ensureVisible(followUpSend);
    await tester.tap(followUpSend);
    await tester.pumpAndSettle();

    // 满 2 轮后输入框收起，展示温和告别提示
    expect(api.requests, hasLength(2));
    final second = api.requests.last;
    expect(second['round'], 2);
    expect(second['initialResponse'], first['initialResponse']);
    expect(second['previousExchange'], {
      'userText': '我总是害怕别人觉得我能力不行',
      'sarahReply': '你最怕他们怎么看你？',
    });
    expect(second['userReply'], '其实我已经连续加班三周了');
    expect(find.byKey(const ValueKey('sarah-followup-input')), findsNothing);
    expect(find.textContaining('先好好照顾自己'), findsOneWidget);
  });

  testWidgets(
      'high-risk crisis note triggers safety guardrail and hides NVC/Pro upsell',
      (tester) async {
    final aiRepository = _PendingAIRepository();
    final bloc = buildBloc(aiRepository);

    addTearDown(() async {
      aiRepository.complete();
      await bloc.close();
    });

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: BlocProvider<RecordBloc>.value(
          value: bloc,
          child: RecordDetailScreen(
            record: Record(
              id: 'crisis-record',
              type: RecordType.quickNote,
              transcription: '我真的活不下去了，想结束自己的生命。',
              createdAt: DateTime(2026, 6, 10, 23, 0),
              updatedAt: DateTime(2026, 6, 10, 23, 0),
              processingMode: ProcessingMode.withNVC,
              nvc: NVCAnalysis(
                observation: '高危记录',
                feelings: const [],
                needs: const [],
                isCrisis: true,
                analyzedAt: DateTime(2026, 6, 10, 23, 1),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('sarah-crisis-guardrail-card')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('sarah-crisis-call-button')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('sarah-layer-perspectives')), findsNothing);
    expect(
      find.byKey(const ValueKey('sarah-followup-toggle-button')),
      findsNothing,
    );
  });
}

class _AuthorizedAIAuthService extends Fake implements AIAuthService {
  @override
  Future<bool> get isAuthorized async => true;
}

class _FakeDailySummaryService extends Fake implements DailySummaryService {
  @override
  bool needsRegeneration(DateTime date, int currentRecordCount) => false;

  @override
  Future<void> deleteDailySummary(DateTime date) async {}
}

class _FakeRecordRepository extends Fake implements RecordRepository {
  @override
  Future<Record?> getRecordById(String id) async => null;

  @override
  Future<Record> updateRecord(Record record) async => record;

  @override
  Future<List<Record>> getRecordsByDate(DateTime date) async => const [];
}

class _PendingAIRepository extends Fake implements AIRepository {
  final Completer<NVCAnalysis> _completer = Completer<NVCAnalysis>();

  void complete() {
    if (_completer.isCompleted) return;
    _completer.complete(
      NVCAnalysis(
        observation: '记录了一段文本',
        feelings: const [
          Feeling(feeling: '平静', intensity: IntensityLevel.medium),
        ],
        needs: const [
          Need(need: '表达', reason: '希望整理想法'),
        ],
        request: '继续观察自己的感受',
        analyzedAt: DateTime(2026, 3, 22, 10, 31),
      ),
    );
  }

  @override
  Future<NVCAnalysis> analyzeWithNVC(String transcription) {
    return _completer.future;
  }

  @override
  bool isConfigured() => true;

  @override
  Future<List<EmotionalPattern>> analyzeEmotionalPatterns(
          List<String> recordIds) =>
      throw UnimplementedError();

  @override
  Future<String> generateJournalSummary(String transcription) =>
      throw UnimplementedError();

  @override
  Future<String> generateJournalTitle(String transcription) =>
      throw UnimplementedError();

  @override
  Future<InsightReport> generateInsightReport(
          List<InsightRequestRecord> records, String weekRange) =>
      throw UnimplementedError();

  @override
  Future<List<MicroExperiment>> generateMicroExperiments(
          List<String> dominantNeeds) =>
      throw UnimplementedError();

  @override
  Future<WeeklyInsight> generateWeeklyInsight(List<String> recordIds) =>
      throw UnimplementedError();

  @override
  Future<List<String>> identifyMoods(String transcription) =>
      throw UnimplementedError();

  @override
  Future<String> transcribeAudioFile(String audioPath) =>
      throw UnimplementedError();

  @override
  Future<String> transcribeAudioStream(Stream<List<int>> audioStream) =>
      throw UnimplementedError();
}
