import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:mindflow/core/services/ai_auth_service.dart';
import 'package:mindflow/core/services/daily_summary_service.dart';
import 'package:mindflow/core/services/review_prompt_service.dart';
import 'package:mindflow/domain/entities/daily_summary.dart';
import 'package:mindflow/domain/entities/deep_analysis_result.dart';
import 'package:mindflow/domain/entities/nvc_analysis.dart';
import 'package:mindflow/domain/entities/record.dart';
import 'package:mindflow/domain/entities/weekly_insight.dart';
import 'package:mindflow/domain/repositories/ai_repository.dart';
import 'package:mindflow/domain/repositories/record_repository.dart';
import 'package:mindflow/domain/usecases/create_quick_note_usecase.dart';
import 'package:mindflow/domain/usecases/get_records_usecase.dart';
import 'package:mindflow/domain/usecases/update_record_usecase.dart';
import 'package:mindflow/presentation/bloc/record/record_bloc.dart';
import 'package:mindflow/presentation/bloc/record/record_event.dart';
import 'package:mindflow/presentation/bloc/record/record_state.dart';
import 'dart:io';

void main() {
  late Directory temp;
  late Box box;
  late ReviewPromptService reviews;
  var calls = 0;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('record_review_test');
    box = await Hive.openBox('review', path: temp.path);
    calls = 0;
    reviews = ReviewPromptService(box,
        available: () async => true,
        request: () async {
          calls++;
        },
        delay: Duration.zero)
      ..canPrompt = () => true;
  });

  tearDown(() async {
    await box.close();
    await temp.delete(recursive: true);
  });

  test('successful NVC save notifies the review service', () async {
    final record = _nvcRecord('nvc-1');
    final bloc = _buildBloc(
      repository: _FakeRecordRepository(nextCreatedRecord: record),
      reviews: reviews,
    );
    addTearDown(bloc.close);

    bloc.add(
      RecordCreateQuickNote(
        mode: ProcessingMode.withNVC,
        transcription: record.transcription,
        nvcAnalysis: record.nvc,
      ),
    );

    await bloc.stream.firstWhere((state) => state.status == RecordStatus.success);
    await Future<void>.delayed(Duration.zero);
    expect(box.get('review_nvc_completed_count'), 1);
    expect(calls, 0);
  });

  test('plain quick notes do not count toward the review prompt', () async {
    final record = Record(
      id: 'quick-1',
      type: RecordType.quickNote,
      transcription: '随手记',
      createdAt: DateTime(2026, 12, 2, 10),
      updatedAt: DateTime(2026, 12, 2, 10),
      processingMode: ProcessingMode.onlyRecord,
    );
    final bloc = _buildBloc(
      repository: _FakeRecordRepository(nextCreatedRecord: record),
      reviews: reviews,
    );
    addTearDown(bloc.close);

    bloc.add(
      const RecordCreateQuickNote(
        mode: ProcessingMode.onlyRecord,
        transcription: '随手记',
      ),
    );

    await bloc.stream.firstWhere((state) => state.status == RecordStatus.success);
    await Future<void>.delayed(Duration.zero);
    expect(box.get('review_nvc_completed_count'), isNull);
    expect(calls, 0);
  });

  test('failed save does not notify the review service', () async {
    final bloc = _buildBloc(
      repository: _FakeRecordRepository(
        nextCreatedRecord: _nvcRecord('unused'),
        shouldFailCreate: true,
      ),
      reviews: reviews,
    );
    addTearDown(bloc.close);

    bloc.add(
      RecordCreateQuickNote(
        mode: ProcessingMode.withNVC,
        transcription: '分析失败也不该弹评分',
        nvcAnalysis: _nvc(),
      ),
    );

    await bloc.stream.firstWhere((state) => state.status == RecordStatus.error);
    await Future<void>.delayed(Duration.zero);
    expect(box.get('review_nvc_completed_count'), isNull);
    expect(calls, 0);
  });
}

RecordBloc _buildBloc({
  required RecordRepository repository,
  required ReviewPromptService reviews,
}) {
  return RecordBloc(
    reviews: reviews,
    createQuickNoteUseCase: CreateQuickNoteUseCase(
      recordRepository: repository,
      aiRepository: _FakeAIRepository(),
    ),
    getRecordsUseCase: GetRecordsUseCase(recordRepository: repository),
    updateRecordUseCase: UpdateRecordUseCase(recordRepository: repository),
    recordRepository: repository,
    aiRepository: _FakeAIRepository(),
    aiAuthService: _FakeAIAuthService(),
    dailySummaryService: _FakeDailySummaryService(),
  );
}

NVCAnalysis _nvc() {
  return NVCAnalysis(
    observation: '观察',
    feelings: const [],
    needs: const [],
    analyzedAt: DateTime(2026, 12, 2, 10),
  );
}

Record _nvcRecord(String id) {
  return Record(
    id: id,
    type: RecordType.quickNote,
    transcription: '一次完整复盘',
    createdAt: DateTime(2026, 12, 2, 10),
    updatedAt: DateTime(2026, 12, 2, 10),
    processingMode: ProcessingMode.withNVC,
    nvc: _nvc(),
  );
}

class _FakeRecordRepository extends Fake implements RecordRepository {
  _FakeRecordRepository({
    required this.nextCreatedRecord,
    this.shouldFailCreate = false,
  });

  final Record nextCreatedRecord;
  final bool shouldFailCreate;
  final List<Record> _records = [];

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
    if (shouldFailCreate) {
      throw Exception('save failed');
    }
    _records.add(nextCreatedRecord);
    return nextCreatedRecord;
  }

  @override
  Future<List<Record>> getAllRecords() async => [..._records];

  @override
  Future<List<Record>> getRecordsByDate(DateTime date) async => [..._records];
}

class _FakeAIRepository extends Fake implements AIRepository {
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
  Future<WeeklyInsight> generateWeeklyInsight(List<String> recordIds) =>
      throw UnimplementedError();

  @override
  Future<NVCAnalysis> analyzeWithNVC(String transcription) =>
      throw UnimplementedError();

  @override
  Future<String> transcribeAudioFile(String audioPath) =>
      throw UnimplementedError();
}

class _FakeAIAuthService extends Fake implements AIAuthService {
  @override
  Future<bool> get isAuthorized async => true;
}

class _FakeDailySummaryService extends Fake implements DailySummaryService {
  @override
  bool needsRegeneration(DateTime date, int currentRecordCount) => false;

  @override
  Future<void> deleteDailySummary(DateTime date) async {}

  @override
  Future<DailySummary?> generateDailySummary(
    DateTime date,
    List<Record> records, {
    bool force = false,
  }) async {
    return null;
  }
}
