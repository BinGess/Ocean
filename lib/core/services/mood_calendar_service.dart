import 'package:mindflow/data/datasources/local/hive_database.dart';
import 'package:mindflow/domain/repositories/record_repository.dart';
import 'package:mindflow/core/services/ocean_record_ownership_service.dart';
import 'package:mindflow/core/services/daily_summary_service.dart';
import 'package:mindflow/domain/entities/record.dart';
import 'package:mindflow/domain/entities/daily_mood_point.dart';

class MoodCalendarService {
  MoodCalendarService(
      this.database, this.records, this.ownership, this.summaries);
  final HiveDatabase database;
  final RecordRepository records;
  final OceanRecordOwnershipService ownership;
  final DailySummaryService summaries;

  // Keep the day view local until the emotion-trend response is confirmed.
  Future<List<DailyMoodPoint>> load(DateTime start, int days) async {
    DateTime day(int n) => DateTime(start.year, start.month, start.day + n);
    final entries = await records.getRecordsByDateRange(
        day(0), day(days).subtract(const Duration(microseconds: 1)));
    final counts = <DateTime, int>{};
    for (final record in entries) {
      final local = record.createdAt.toLocal();
      final key = DateTime(local.year, local.month, local.day);
      counts[key] = (counts[key] ?? 0) + 1;
    }
    return List.generate(days, (i) {
      final date = day(i);
      final id = date.toIso8601String().split('T').first;
      final summary = summaries.getDailySummary(date);
      final visible = ownership.isEntityVisible(
          entityType: 'daily_mood',
          entityId: id,
          accountKey: ownership.activeAccount);
      final path = visible ? database.settingsBox.get('daily_mood_$id') : null;
      return DailyMoodPoint(date,
          summaryScore: summary?.score,
          recordCount: counts[date] ?? 0,
          moodImagePath:
              path is String ? path : summary?.recommendedMoodImagePath);
    });
  }

  // getAllRecords may synchronize. Use the ownership-filtered local range instead.
  Future<List<Record>> localHistory() => records.getRecordsByDateRange(
      DateTime(1), DateTime(9999, 12, 31, 23, 59, 59));
}
