import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindflow/core/services/ai_auth_service.dart';
import 'package:mindflow/core/services/daily_summary_service.dart';
import 'package:mindflow/domain/entities/daily_summary.dart';
import 'package:mindflow/domain/entities/nvc_analysis.dart';
import 'package:mindflow/domain/entities/deep_analysis_result.dart';
import 'package:mindflow/domain/entities/record.dart';
import 'package:mindflow/domain/repositories/ai_repository.dart';
import 'package:mindflow/domain/repositories/audio_repository.dart';
import 'package:mindflow/domain/repositories/record_repository.dart';
import 'package:mindflow/domain/usecases/create_quick_note_usecase.dart';
import 'package:mindflow/domain/usecases/get_records_usecase.dart';
import 'package:mindflow/domain/usecases/update_record_usecase.dart';
import 'package:mindflow/l10n/app_localizations.dart';
import 'package:mindflow/presentation/bloc/audio/audio_bloc.dart';
import 'package:mindflow/presentation/bloc/record/record_bloc.dart';
import 'package:mindflow/presentation/bloc/record/record_event.dart';
import 'package:mindflow/presentation/bloc/record/record_state.dart';
import 'package:mindflow/core/network/ocean_api_client.dart';
import 'package:mindflow/presentation/screens/home/emotion_input_screen.dart';

void main() {
  RecordBloc buildBloc(
      _FakeAIRepository aiRepository, _FakeAIAuthService auth) {
    final repository = _FakeRecordRepository();
    final bloc = RecordBloc(
      createQuickNoteUseCase: CreateQuickNoteUseCase(
          recordRepository: repository, aiRepository: aiRepository),
      getRecordsUseCase: GetRecordsUseCase(recordRepository: repository),
      updateRecordUseCase: UpdateRecordUseCase(recordRepository: repository),
      recordRepository: repository,
      aiRepository: aiRepository,
      aiAuthService: auth,
      dailySummaryService: _FakeDailySummaryService(),
    );
    addTearDown(bloc.close);
    return bloc;
  }

  for (final revokedDuringRequest in [false, true]) {
    test(
        'file transcription requires consent and retries after grant (revoked in flight: $revokedDuringRequest)',
        () async {
      final auth = _FakeAIAuthService()..allowed = revokedDuringRequest;
      final ai = _FakeAIRepository()..revoked = revokedDuringRequest;
      final bloc = buildBloc(ai, auth);
      bloc.add(const RecordTranscribe('voice.wav'));
      final blocked = await bloc.stream
          .firstWhere((s) => s.status == RecordStatus.needsAIAuth);
      expect(blocked.needsTranscriptionAuth, isTrue);
      expect(blocked.hasTranscriptionError, isFalse);
      expect(ai.calls, revokedDuringRequest ? 1 : 0);
      auth.allowed = true;
      ai.revoked = false;
      bloc.add(const RecordTranscribe('voice.wav'));
      final done = await bloc.stream.firstWhere((s) => s.transcription == '内容');
      expect(done.needsTranscriptionAuth, isFalse);
    });
  }

  test('proxy exceptions do not reach the user', () async {
    final bloc =
        buildBloc(_FakeAIRepository()..fail = true, _FakeAIAuthService());
    bloc.add(const RecordAnalyzeNVC('测试'));
    final error = await bloc.stream.firstWhere((s) => s.hasError);
    expect(error.errorMessage, '分析服务暂时不可用，请稍后重试');
  });

  testWidgets('voice input can be declined without losing the typed draft',
      (tester) async {
    final audioBloc = AudioBloc(audioRepository: _FakeAudioRepository());
    final recordBloc =
        buildBloc(_FakeAIRepository(), _FakeAIAuthService()..allowed = false);
    addTearDown(audioBloc.close);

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
        home: MultiBlocProvider(
          providers: [
            BlocProvider<AudioBloc>.value(value: audioBloc),
            BlocProvider<RecordBloc>.value(value: recordBloc),
          ],
          child: const EmotionInputScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.calendar_month_rounded), findsOneWidget);
    expect(find.text('AI服务授权'), findsNothing);
    expect(find.textContaining(RegExp(r'\d+月\d+日·')), findsNothing);
    await tester.enterText(find.byType(TextField), '原来的草稿');
    await tester.tap(find.byIcon(Icons.mic_none_rounded));
    await tester.pumpAndSettle();
    expect(find.textContaining('语音识别与 AI 分析服务'), findsOneWidget);
    await tester.tap(find.text('改用手动输入'));
    await tester.pumpAndSettle();
    expect(find.text('原来的草稿'), findsOneWidget);
    expect(audioBloc.state.isRecording, isFalse);
    expect(find.text('AI服务授权'), findsNothing);
  });

  testWidgets('NVC confirmation completion saves record and exits input screen',
      (tester) async {
    final audioBloc = AudioBloc(audioRepository: _FakeAudioRepository());
    final repository = _FakeRecordRepository();
    final aiRepository = _FakeAIRepository();
    final recordBloc = RecordBloc(
      createQuickNoteUseCase: CreateQuickNoteUseCase(
        recordRepository: repository,
        aiRepository: aiRepository,
      ),
      getRecordsUseCase: GetRecordsUseCase(recordRepository: repository),
      updateRecordUseCase: UpdateRecordUseCase(recordRepository: repository),
      recordRepository: repository,
      aiRepository: aiRepository,
      aiAuthService: _FakeAIAuthService(),
      dailySummaryService: _FakeDailySummaryService(),
    );

    addTearDown(() async {
      await audioBloc.close();
      await recordBloc.close();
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
        home: MultiBlocProvider(
          providers: [
            BlocProvider<AudioBloc>.value(value: audioBloc),
            BlocProvider<RecordBloc>.value(value: recordBloc),
          ],
          child: Builder(
            builder: (context) {
              return TextButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => MultiBlocProvider(
                        providers: [
                          BlocProvider<AudioBloc>.value(value: audioBloc),
                          BlocProvider<RecordBloc>.value(value: recordBloc),
                        ],
                        child: const EmotionInputScreen(),
                      ),
                    ),
                  );
                },
                child: const Text('open input'),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('open input'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '今天发布流程卡住了');
    await tester.tap(find.text('让 Sarah 回应'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    // 自动落库并直接进入统一四层心事详情页（跳过二次确认浮层）
    expect(repository.createdRecords, hasLength(1));
    expect(repository.createdRecords.single.processingMode,
        ProcessingMode.withNVC);
    expect(repository.createdRecords.single.nvc?.observation, '今天发布流程卡住了');
    expect(repository.createdRecords.single.nvc?.comfort, isNotEmpty);
    expect(repository.createdRecords.single.nvc?.narrative, isNotEmpty);
    expect(find.byType(EmotionInputScreen), findsNothing);
    expect(find.text('Sarah 的第一句安抚'), findsOneWidget);
    expect(find.text('Sarah 帮你理一理'), findsOneWidget);
    expect(find.textContaining('仅供参考'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('record-detail-done-button')),
    );
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('open input'), findsOneWidget);
  });
}

class _FakeAudioRepository extends Fake implements AudioRepository {}

class _FakeRecordRepository extends Fake implements RecordRepository {
  final List<Record> createdRecords = [];

  @override
  Future<Record> createQuickNote({
    required String transcription,
    String? audioUrl,
    double? duration,
    ProcessingMode? processingMode,
    List<String>? moods,
    List<String>? needs,
    NVCAnalysis? nvc,
    List<DeepAnalysisResult>? deepAnalyses,
    DateTime? createdAt,
  }) async {
    final record = Record(
      id: 'record-${createdRecords.length + 1}',
      type: RecordType.quickNote,
      transcription: transcription,
      createdAt: createdAt ?? DateTime(2026, 5, 24),
      updatedAt: createdAt ?? DateTime(2026, 5, 24),
      audioUrl: audioUrl,
      duration: duration,
      processingMode: processingMode,
      moods: moods,
      needs: needs,
      nvc: nvc,
      deepAnalyses: deepAnalyses,
    );
    createdRecords.add(record);
    return record;
  }

  @override
  Future<List<Record>> getRecordsByDate(DateTime date) async {
    return createdRecords
        .where((record) =>
            record.createdAt.year == date.year &&
            record.createdAt.month == date.month &&
            record.createdAt.day == date.day)
        .toList();
  }

  @override
  Future<List<Record>> getAllRecords() async => createdRecords;
}

class _FakeAIRepository extends Fake implements AIRepository {
  bool revoked = false;
  bool fail = false;
  int calls = 0;
  @override
  Future<String> transcribeAudioFile(String audioPath) async {
    calls++;
    if (revoked) throw StateError('ai_authorization_required');
    return '内容';
  }

  @override
  bool isConfigured() => true;

  @override
  Future<NVCAnalysis> analyzeWithNVC(String transcription) async {
    if (fail) throw const OceanApiException('private error details');
    return NVCAnalysis(
      observation: transcription,
      feelings: const [
        Feeling(feeling: '焦虑', intensity: IntensityLevel.high),
      ],
      needs: const [
        Need(need: '支持', reason: '希望流程可以稳定保存'),
      ],
      request: '先确认保存能完成',
      insight: '你正在把问题拆成可验证的步骤。',
      analyzedAt: DateTime(2026, 5, 24, 10),
    );
  }
}

class _FakeAIAuthService extends Fake implements AIAuthService {
  bool allowed = true;
  @override
  Future<bool> get isAuthorized async => allowed;
}

class _FakeDailySummaryService extends Fake implements DailySummaryService {
  @override
  Future<void> deleteDailySummary(DateTime date) async {}

  @override
  bool needsRegeneration(DateTime date, int currentRecordCount) => false;

  @override
  Future<DailySummary?> generateDailySummary(
    DateTime date,
    List<Record> records, {
    bool force = false,
  }) async {
    return null;
  }
}
