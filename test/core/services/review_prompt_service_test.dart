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
    now = DateTime.utc(2026, 6, 1);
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

  test('does not prompt after the first or second saved NVC reflection',
      () async {
    await service.savedNvc();
    expect(calls, 0);
    await service.savedNvc();
    expect(calls, 0);
    expect(box.get('review_nvc_prompted'), isNull);
  });

  test('prompts once after the third saved NVC reflection', () async {
    await service.savedNvc();
    await service.savedNvc();
    await service.savedNvc();
    expect(calls, 1);
    expect(box.get('review_nvc_completed_count'), 3);
    expect(box.get('review_nvc_prompted'), isTrue);
  });

  test('does not prompt again after the Hive flag is persisted', () async {
    await service.savedNvc();
    await service.savedNvc();
    await service.savedNvc();
    expect(calls, 1);

    await service.savedNvc();
    expect(calls, 1);

    final laterSession = ReviewPromptService(box,
        now: () => now.add(const Duration(days: 120)),
        available: () async => true,
        request: () async {
          calls++;
        },
        delay: Duration.zero)
      ..canPrompt = () => true;
    await laterSession.savedNvc();
    expect(calls, 1);
    expect(box.get('review_nvc_prompted'), isTrue);
  });

  test('third NVC save still prompts after a recent weekly read', () async {
    await service.readWeekly();
    expect(calls, 1);
    await service.savedNvc();
    await service.savedNvc();
    await service.savedNvc();
    expect(calls, 2);
    expect(box.get('review_nvc_prompted'), isTrue);
  });

  test('paywall, lock, recording guard and lifetime cap suppress prompts',
      () async {
    service.paywalls = 1;
    await service.readWeekly();
    service.paywalls = 0;
    service.canPrompt = () => false;
    await service.savedNvc();
    await service.savedNvc();
    await service.savedNvc();
    expect(calls, 0);
    expect(box.get('review_nvc_prompted'), isNull);

    service.canPrompt = () => true;
    await box.putAll({
      'review_prompt_shown_count': 3,
      'review_first_weekly_letter_read': false
    });
    await service.readWeekly();
    expect(calls, 0);
  });
}
