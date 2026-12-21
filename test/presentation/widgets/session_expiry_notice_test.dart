import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindflow/core/di/injection.dart';
import 'package:mindflow/core/network/ocean_api_client.dart';
import 'package:mindflow/core/services/ocean_account_cache_service.dart';
import 'package:mindflow/core/services/ocean_account_service.dart';
import 'package:mindflow/core/services/ocean_sync_service.dart';
import 'package:mindflow/l10n/app_localizations.dart';
import 'package:mindflow/presentation/screens/account/account_entry_screen.dart';
import 'package:mindflow/presentation/widgets/session_expiry_notice.dart';

void main() {
  const message = '登录已过期，请重新登录以同步数据';
  late OceanAccountDataRefreshService refresh;
  late _Sync sync;
  setUp(() {
    refresh = OceanAccountDataRefreshService();
    sync = _Sync();
    getIt.registerSingleton<OceanAccountService>(OceanAccountService(
        api: _Api(),
        syncService: sync,
        cacheService: _Cache(),
        refreshService: refresh));
  });
  tearDown(() async {
    await getIt.reset();
    refresh.dispose();
  });
  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
        locale: const Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates
        ],
        home: Builder(builder: (context) {
          void signIn() {
            Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (page) => AccountEntryScreen(
                    onComplete: () => Navigator.pop(page),
                    onSkip: () => Navigator.pop(page))));
          }

          return Scaffold(
              body: Column(children: [
            TextButton(onPressed: signIn, child: const Text('账号入口')),
            SessionExpiryPrompt(account: refresh, onSignIn: signIn),
          ]));
        })));
    await tester.pumpAndSettle();
    refresh.notifySessionExpired();
    await tester.pump();
    expect(find.text(message), findsOneWidget);
  }

  testWidgets('5 秒自动消失；同一会话重复过期不会续时或重弹', (tester) async {
    await open(tester);
    await tester.pump(const Duration(seconds: 4));
    refresh.notifySessionExpired();
    await tester.pump();
    expect(find.text(message), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(message), findsNothing);
    refresh.notifySessionExpired();
    await tester.pump();
    expect(find.text(message), findsNothing);
  });
  for (final entry in ['重新登录', '账号入口']) {
    testWidgets('从$entry完成短信登录后，未到 5 秒返回也不残留提示', (tester) async {
      await open(tester);
      await tester.tap(find.text(entry));
      await tester.pumpAndSettle();
      expect(find.text(message), findsNothing);
      await tester.enterText(
          find.widgetWithText(TextField, '手机号'), '13800138000');
      await tester.enterText(find.widgetWithText(TextField, '验证码'), '123456');
      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, '登录'));
      await tester.pump();
      expect(refresh.expiryNotice.value, SessionExpiryNotice.none);
      sync.upload.complete(const OceanSyncResult(cursor: '1'));
      await tester.pumpAndSettle();
      expect(find.text('账号入口'), findsOneWidget);
      expect(find.text(message), findsNothing);
      refresh.notifySessionExpired(); // 新会话后来真的过期，仍能正常提示。
      await tester.pump();
      expect(find.text(message), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });
  }
}

class _Api extends Fake implements OceanAccountApi {
  @override
  Future<String?> get currentAccountKey async => 'test-user';
  @override
  Future<OceanAuthTokens> loginWithSms(
          {required String phone, required String code}) async =>
      const OceanAuthTokens(accessToken: 'access', refreshToken: 'refresh');
}

class _Sync extends Fake implements OceanAccountSyncService {
  late final upload = Completer<OceanSyncResult>();
  @override
  Future<OceanSyncResult> pushAllLocalData() => upload.future;
  @override
  Future<OceanSyncResult> restoreSnapshot({CancelToken? cancelToken}) async =>
      const OceanSyncResult(cursor: '1');
}

class _Cache extends Fake implements OceanAccountCacheService {}
