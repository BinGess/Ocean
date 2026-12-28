import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../data/datasources/local/hive_database.dart';
import '../../domain/entities/record.dart';
import '../../domain/repositories/record_repository.dart';

/// Native App Store review prompt bridge.
abstract class AppReviewClient {
  Future<bool> isAvailable();

  Future<void> requestReview();
}

/// iOS MethodChannel client for `SKStoreReviewController.requestReview`.
class MethodChannelAppReviewClient implements AppReviewClient {
  static const channelName = 'mindflow/app_review';
  static const _channel = MethodChannel(channelName);

  const MethodChannelAppReviewClient();

  @override
  Future<bool> isAvailable() async {
    if (kIsWeb) return false;
    if (defaultTargetPlatform != TargetPlatform.iOS) return false;

    try {
      final available = await _channel.invokeMethod<bool>('isAvailable');
      return available ?? false;
    } on MissingPluginException {
      return false;
    } catch (e) {
      debugPrint('AppReviewClient: isAvailable failed: $e');
      return false;
    }
  }

  @override
  Future<void> requestReview() async {
    await _channel.invokeMethod<void>('requestReview');
  }
}

/// Requests the system review prompt after the user completes reflections.
///
/// A completed reflection is a successfully saved NVC analysis record.
/// The prompt is shown once, after the 3rd completion, and never during
/// recording or after a failed save.
class AppReviewService {
  static const int promptThreshold = 3;
  static const int promptVersion = 1;
  static const String promptedFlagKey = 'app_review_prompted';
  static const String promptedVersionKey = 'app_review_prompted_version';
  static const String completedCountKey =
      'app_review_completed_reflection_count';

  final HiveDatabase database;
  final RecordRepository recordRepository;
  final AppReviewClient reviewClient;
  final Duration promptDelay;

  bool _inFlight = false;

  AppReviewService({
    required this.database,
    required this.recordRepository,
    required this.reviewClient,
    this.promptDelay = const Duration(milliseconds: 800),
  });

  /// Call only after a record has been saved successfully.
  Future<void> onSuccessfulRecordSaved(Record record) async {
    if (!isCompletedReflection(record)) {
      return;
    }
    if (_inFlight) {
      return;
    }

    _inFlight = true;
    try {
      if (_hasPromptedCurrentVersion()) {
        await _persistCompletedCount(await _countCompletedReflections());
        return;
      }

      final completedCount = await _countCompletedReflections();
      await _persistCompletedCount(completedCount);

      if (completedCount < promptThreshold) {
        return;
      }

      final available = await reviewClient.isAvailable();
      if (!available) {
        return;
      }

      if (promptDelay > Duration.zero) {
        await Future<void>.delayed(promptDelay);
      }

      // Persist first so a crash or process kill cannot retrigger the prompt.
      await _markPrompted();
      try {
        await reviewClient.requestReview();
      } catch (e) {
        await _clearPrompted();
        rethrow;
      }
    } catch (e) {
      debugPrint('AppReviewService: review prompt failed: $e');
    } finally {
      _inFlight = false;
    }
  }

  static bool isCompletedReflection(Record record) {
    return record.nvc != null ||
        record.processingMode == ProcessingMode.withNVC;
  }

  Future<int> _countCompletedReflections() async {
    final records = await recordRepository.getAllRecords();
    return records.where(isCompletedReflection).length;
  }

  bool _hasPromptedCurrentVersion() {
    final prompted = database.settingsBox.get(promptedFlagKey) == true;
    final version = database.settingsBox.get(promptedVersionKey);
    return prompted && version == promptVersion;
  }

  Future<void> _persistCompletedCount(int count) {
    return database.settingsBox.put(completedCountKey, count);
  }

  Future<void> _markPrompted() async {
    await database.settingsBox.put(promptedFlagKey, true);
    await database.settingsBox.put(promptedVersionKey, promptVersion);
  }

  Future<void> _clearPrompted() async {
    await database.settingsBox.delete(promptedFlagKey);
    await database.settingsBox.delete(promptedVersionKey);
  }
}
