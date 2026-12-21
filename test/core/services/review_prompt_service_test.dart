import 'package:flutter_test/flutter_test.dart';
import 'package:mindflow/core/services/review_prompt_service.dart';
import 'package:hive/hive.dart';
import 'dart:io';

void main() {
  late Directory temp;
  late Box box;
  late ReviewPromptService service;
  var now = DateTime.utc(2026, 6, 1);
  int calls = 0;
  setUp(() async {
    temp = await Directory.systemTemp.createTemp();
    box = await Hive.openBox('review', path: temp.path);
    calls = 0;
    service = ReviewPromptService(box,
        now: () => now,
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
  test('only second saved NVC asks, weekly read respects cooldown', () async {
    await service.savedNvc();
    expect(calls, 0);
    await service.savedNvc();
    expect(calls, 1);
    await service.savedNvc();
    now = now.add(const Duration(days: 89));
    await service.readWeekly();
    expect(calls, 1);
    now = now.add(const Duration(days: 1));
    await service.readWeekly();
    expect(calls, 1);
  });
  test('first weekly read and second save 90 days apart', () async {
    await service.readWeekly();
    expect(calls, 1);
    now = now.add(const Duration(days: 90));
    await service.savedNvc();
    await service.savedNvc();
    expect(calls, 2);
  });
  test('paywall, lock, recording guard and lifetime cap suppress prompts',
      () async {
    service.paywalls = 1;
    await service.readWeekly();
    service.paywalls = 0;
    service.canPrompt = () => false;
    await service.savedNvc();
    await service.savedNvc();
    service.canPrompt = () => true;
    await box.putAll({
      'review_prompt_shown_count': 3,
      'review_first_weekly_letter_read': false
    });
    await service.readWeekly();
    expect(calls, 0);
  });
}
