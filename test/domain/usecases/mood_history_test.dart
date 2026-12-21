import 'package:flutter_test/flutter_test.dart';
import 'package:mindflow/domain/entities/daily_mood_point.dart';
import 'package:mindflow/domain/entities/record.dart';
import 'package:mindflow/domain/usecases/build_recurring_pattern_usecase.dart';
import 'package:mindflow/domain/entities/nvc_analysis.dart';
import 'package:mindflow/core/services/pro_subscription_service.dart';

void main() {
  test('mood estimates are display only and gaps stay null', () {
    final date = DateTime(2026);
    int? score(String? image, [int? value]) =>
        DailyMoodPoint(date, moodImagePath: image, summaryScore: value).value;
    expect(score(null), isNull);
    expect(score('assets/images/moods/happy.png'), 9);
    expect(score('sad.png', 0), 0);
    expect(score('anxious.png'), 3);
    expect(score('unknown'), isNull);
  });
  test(
      'history splits and deduplicates tags and includes current record just once',
      () {
    final date = DateTime(2026);
    final first = QuickNoteFactory.quickNote(
        id: '1',
        transcription: '',
        createdAt: date,
        moods: ['平静、平静'],
        nvc: NVCAnalysis(observation: '', analyzedAt: date, feelings: const [
          Feeling(feeling: '低落', intensity: IntensityLevel.low)
        ], needs: const [
          Need(need: '休息, 自由/休息', reason: '')
        ]));
    expect(moodTags(first), ['平静']);
    expect(needTags(first), ['休息', '自由']);
    final second = first.copyWith(
        id: '2', createdAt: DateTime(2026, 2), needs: ['休息'], moods: ['焦虑']);
    final third = second.copyWith(id: '3', createdAt: DateTime(2026, 3));
    final counts = const BuildRecurringPatternUseCase()(
        [first, second, third], recordTags(first),
        current: third);
    expect(counts.length, 1);
    expect(counts.values.single.map((r) => r.id), ['3', '2', '1']);
  });
  test('subscriptions use the store product period', () {
    expect(
        ProSubscriptionService.period(
                ProSubscriptionService.yearlySubscriptionId)
            ?.inDays,
        365);
    expect(
        ProSubscriptionService.period(
                ProSubscriptionService.monthlySubscriptionId)
            ?.inDays,
        30);
    expect(ProSubscriptionService.period('unknown'), isNull);
  });
}
