import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:mindflow/core/di/injection.dart';
import 'package:mindflow/core/services/app_lock_service.dart';
import 'package:mindflow/core/services/ocean_account_service.dart';
import 'package:mindflow/core/services/push_notification_service.dart';
import 'package:mindflow/data/datasources/local/hive_database.dart';
import 'package:mindflow/l10n/app_localizations.dart';
import 'package:mindflow/main.dart';
import 'package:mindflow/presentation/screens/splash/splash_screen.dart';

void main() {
  testWidgets(
      'entry waits for the local lock check, with no minimum splash time',
      (tester) async {
    final lock = _Lock();
    getIt.registerSingleton<AppLockService>(lock);
    getIt.registerSingleton<HiveDatabase>(
        HiveDatabase()..settingsBox = _Settings());
    getIt.registerSingleton<OceanAccountService>(_Account());
    getIt.registerSingleton<PushNotificationService>(_Push());
    addTearDown(getIt.reset);
    await tester.pumpWidget(const MaterialApp(
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates
      ],
      home: AppEntryPoint(),
    ));
    await tester.pump();
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
    lock.ready.complete(false);
    await tester.pump();
    await tester.pump(); // 不推进时钟，也能显示年龄确认入口
    expect(find.byType(SplashScreen), findsNothing);
    expect(find.byType(FilledButton), findsOneWidget);
  });
}

class _Lock extends Fake implements AppLockService {
  final ready = Completer<bool>();
  @override
  Future<bool> shouldShowLockScreen() => ready.future;
}

class _Settings extends Fake implements Box<dynamic> {
  @override
  dynamic get(dynamic key, {dynamic defaultValue}) =>
      key == 'onboarding_completed' ? true : defaultValue;
}

class _Account extends Fake implements OceanAccountService {
  @override
  Future<bool> restoreSignedInSession() async => true;
}

class _Push extends Fake implements PushNotificationService {
  @override
  Future<void> init() async {}
}
