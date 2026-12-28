import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:mindflow/core/services/app_review_service.dart';
import 'package:mindflow/data/datasources/local/hive_database.dart';
import 'package:mindflow/domain/entities/nvc_analysis.dart';
import 'package:mindflow/domain/entities/record.dart';
import 'package:mindflow/domain/repositories/record_repository.dart';

void main() {
  late Directory tempDirectory;
  late Box<dynamic> settingsBox;
  late HiveDatabase database;
  late _FakeRecordRepository repository;
  late _FakeAppReviewClient reviewClient;
  late AppReviewService service;

  setUp(() async {
    tempDirectory = await Directory.systemTemp.createTemp('app_review_test');
    Hive.init(tempDirectory.path);
    settingsBox = await Hive.openBox<dynamic>('settings');
    database = HiveDatabase()..settingsBox = settingsBox;
    repository = _FakeRecordRepository();
    reviewClient = _FakeAppReviewClient();
    service = AppReviewService(
      database: database,
      recordRepository: repository,
      reviewClient: reviewClient,
      promptDelay: Duration.zero,
    );
  });

  tearDown(() async {
    await settingsBox.close();
    await tempDirectory.delete(recursive: true);
  });

  test('does not prompt after the first or second completed reflection',
      () async {
    final first = _nvcRecord('r1');
    repository.records.add(first);
    await service.onSuccessfulRecordSaved(first);
    expect(reviewClient.requestCount, 0);

    final second = _nvcRecord('r2');
    repository.records.add(second);
    await service.onSuccessfulRecordSaved(second);
    expect(reviewClient.requestCount, 0);
    expect(settingsBox.get(AppReviewService.promptedFlagKey), isNull);
  });

  test('prompts once after the third completed reflection', () async {
    repository.records.addAll([
      _nvcRecord('r1'),
      _nvcRecord('r2'),
    ]);

    final third = _nvcRecord('r3');
    repository.records.add(third);
    await service.onSuccessfulRecordSaved(third);

    expect(reviewClient.requestCount, 1);
    expect(settingsBox.get(AppReviewService.promptedFlagKey), isTrue);
    expect(
      settingsBox.get(AppReviewService.promptedVersionKey),
      AppReviewService.promptVersion,
    );
    expect(
      settingsBox.get(AppReviewService.completedCountKey),
      3,
    );
  });

  test('does not prompt again after the flag and version are persisted',
      () async {
    repository.records.addAll([
      _nvcRecord('r1'),
      _nvcRecord('r2'),
      _nvcRecord('r3'),
    ]);
    await service.onSuccessfulRecordSaved(repository.records.last);
    expect(reviewClient.requestCount, 1);

    final fourth = _nvcRecord('r4');
    repository.records.add(fourth);
    await service.onSuccessfulRecordSaved(fourth);

    expect(reviewClient.requestCount, 1);
  });

  test('ignores quick notes that are not completed reflections', () async {
    repository.records.addAll([
      _nvcRecord('r1'),
      _nvcRecord('r2'),
    ]);

    final quickNote = Record(
      id: 'quick-1',
      type: RecordType.quickNote,
      transcription: '只是随手记一句',
      createdAt: DateTime(2026, 12, 1, 9),
      updatedAt: DateTime(2026, 12, 1, 9),
      processingMode: ProcessingMode.onlyRecord,
    );
    repository.records.add(quickNote);
    await service.onSuccessfulRecordSaved(quickNote);

    expect(reviewClient.requestCount, 0);
    expect(settingsBox.get(AppReviewService.promptedFlagKey), isNull);
  });

  test('does not persist the prompt flag when the native client is unavailable',
      () async {
    reviewClient.available = false;
    repository.records.addAll([
      _nvcRecord('r1'),
      _nvcRecord('r2'),
      _nvcRecord('r3'),
    ]);

    await service.onSuccessfulRecordSaved(repository.records.last);

    expect(reviewClient.requestCount, 0);
    expect(settingsBox.get(AppReviewService.promptedFlagKey), isNull);
  });

  test('clears the prompt flag when the native request fails so it can retry',
      () async {
    reviewClient.shouldThrow = true;
    repository.records.addAll([
      _nvcRecord('r1'),
      _nvcRecord('r2'),
      _nvcRecord('r3'),
    ]);

    await service.onSuccessfulRecordSaved(repository.records.last);

    expect(reviewClient.requestCount, 1);
    expect(settingsBox.get(AppReviewService.promptedFlagKey), isNull);

    reviewClient.shouldThrow = false;
    await service.onSuccessfulRecordSaved(repository.records.last);
    expect(reviewClient.requestCount, 2);
    expect(settingsBox.get(AppReviewService.promptedFlagKey), isTrue);
  });
}

NVCAnalysis _nvc() {
  return NVCAnalysis(
    observation: '今天开会被打断',
    feelings: const [],
    needs: const [],
    analyzedAt: DateTime(2026, 12, 1, 9),
  );
}

Record _nvcRecord(String id) {
  return Record(
    id: id,
    type: RecordType.quickNote,
    transcription: '一次完整复盘',
    createdAt: DateTime(2026, 12, 1, 9),
    updatedAt: DateTime(2026, 12, 1, 9),
    processingMode: ProcessingMode.withNVC,
    nvc: _nvc(),
  );
}

class _FakeAppReviewClient implements AppReviewClient {
  bool available = true;
  bool shouldThrow = false;
  int requestCount = 0;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<void> requestReview() async {
    requestCount += 1;
    if (shouldThrow) {
      throw Exception('native review failed');
    }
  }
}

class _FakeRecordRepository extends Fake implements RecordRepository {
  final List<Record> records = [];

  @override
  Future<List<Record>> getAllRecords() async => [...records];
}
