import 'package:flutter_test/flutter_test.dart';
import 'package:mindflow/core/services/push_notification_service.dart';
import 'package:mindflow/core/network/ocean_api_client.dart';
import 'package:flutter/services.dart';

class _Devices extends Fake implements OceanDeviceApi {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('mindflow/push_notifications');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late PushNotificationService service;
  final calls = <MethodCall>[];
  bool allowed = false;
  setUp(() {
    calls.clear();
    allowed = false;
    service = PushNotificationService(deviceApi: _Devices());
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'ready') return {'type': 'voice_widget'};
      if (call.method == 'authorize') return allowed;
      if (call.method == 'schedule') return true;
      return null;
    });
  });
  tearDown(() {
    service.dispose();
    messenger.setMockMethodCallHandler(channel, null);
  });
  test('cold widget intent waits for navigation without startup prompt',
      () async {
    await service.init();
    expect(calls.map((c) => c.method), isNot(contains('authorize')));
    expect(service.pending?.type, PushNotificationType.voice);
    final event = service.onNotificationTap.first;
    service.resumePending();
    expect((await event).type, PushNotificationType.voice);
  });
  test(
      'denied requests do not schedule, change replaces and cancel needs no permission',
      () async {
    Future<bool> set(bool on, int h) =>
        service.schedule(enabled: on, hour: h, minute: 15, body: 'Reminder');
    expect(await set(true, 21), isFalse);
    expect(calls.last.method, 'authorize');
    allowed = true;
    expect(await set(true, 21), isTrue);
    expect(await set(true, 19), isTrue);
    expect(calls.last.arguments['hour'], 19);
    calls.clear();
    expect(await set(false, 19), isTrue);
    expect(calls.single.arguments['enabled'], false);
  });
}
