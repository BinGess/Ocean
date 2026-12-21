import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';
import 'package:mindflow/core/di/injection.dart';
import 'package:mindflow/core/services/pro_subscription_service.dart';
import 'package:mindflow/l10n/app_localizations.dart';
import 'package:mindflow/presentation/screens/pro/pro_purchase_screen.dart';

class _FakeProSubscriptionService extends Fake
    implements ProSubscriptionService {
  final _statusController = StreamController<bool>.broadcast();
  final _priceController = StreamController<void>.broadcast();

  @override
  Stream<bool> get statusStream => _statusController.stream;

  @override
  Stream<void> get priceStream => _priceController.stream;

  @override
  bool get isPro => false;

  @override
  String? errorMessage;

  @override
  Future<void> restorePurchases() async {
    _statusController.add(false);
  }

  @override
  bool get loading => false;

  @override
  ProductDetails? get productDetails => products.firstOrNull;

  @override
  List<ProductDetails> products = [];

  @override
  Future<void> reloadProducts() async {
    reloads++;
  }

  @override
  SK2SubscriptionPeriod? trialFor(String id) =>
      id == ProSubscriptionService.yearlySubscriptionId
          ? const SK2SubscriptionPeriod(
              value: 7, unit: SK2SubscriptionPeriodUnit.day)
          : null;

  int reloads = 0;
  String? purchasedId;
  @override
  Future<bool> purchase({String? productId}) async {
    purchasedId = productId;
    return true;
  }

  void disposeFake() {
    _statusController.close();
    _priceController.close();
  }
}

void main() {
  late _FakeProSubscriptionService fakeProService;

  setUp(() {
    fakeProService = _FakeProSubscriptionService();
    getIt.registerSingleton<ProSubscriptionService>(fakeProService);
  });

  tearDown(() {
    fakeProService.disposeFake();
    if (getIt.isRegistered<ProSubscriptionService>()) {
      getIt.unregister<ProSubscriptionService>();
    }
  });

  const app = MaterialApp(
    locale: Locale('zh'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: ProPurchaseScreen(),
  );

  testWidgets('恢复失败提示重试，不误报没有购买记录', (tester) async {
    await tester.pumpWidget(app);
    await tester.pump();
    expect(fakeProService.reloads, 1);
    fakeProService._priceController.add(null);
    await tester.pumpAndSettle();
    final restore = find.text('恢复购买');
    await tester.ensureVisible(restore);
    await tester.pumpAndSettle();
    fakeProService.errorMessage = 'purchase_update_failed';
    await tester.tap(restore);
    await tester.pumpAndSettle();
    expect(find.text('暂时无法确认订阅，请稍后重试'), findsOneWidget);
    expect(find.text('未找到可恢复的购买记录'), findsNothing);
    expect(find.text('purchase_update_failed'), findsNothing);
  });

  testWidgets('Pro 购买页突出深入分析和导出权益，不展示 iCloud 权益', (tester) async {
    await tester.pumpWidget(app);
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNull);
    expect(find.textContaining('¥1'), findsNothing);
    for (final format in ['Markdown', 'CSV', 'JSON']) {
      expect(find.textContaining(format), findsOneWidget);
    }
    final sarah = tester.getTopLeft(find.text('Sarah 每周来信与本周回顾')).dy;
    expect(tester.getTopLeft(find.text('5 种深入分析')).dy, lessThan(sarah));
    expect(sarah, lessThan(tester.getTopLeft(find.text('导出所有记录')).dy));
    fakeProService._priceController.add(null);
    await tester.pumpAndSettle();
    expect(find.text('重新获取价格'), findsOneWidget);
    expect(find.byType(ElevatedButton), findsNothing);
    await tester.ensureVisible(find.text('重新获取价格'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('重新获取价格'));
    await tester.pump();
    expect(fakeProService.reloads, 2);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('重新获取价格'), findsNothing);
    expect(find.text('导出所有记录'), findsOneWidget);
    expect(find.text('iCloud 云同步'), findsNothing);
    expect(find.textContaining('iCloud'), findsNothing);
    ProductDetails plan(String id, String price) => ProductDetails(
        id: id,
        title: id,
        description: '',
        price: price,
        rawPrice: 7,
        currencyCode: 'EUR');
    fakeProService.products = [
      plan(ProSubscriptionService.monthlySubscriptionId, '€7')
    ];
    fakeProService._priceController.add(null);
    await tester.pumpAndSettle();
    expect(find.text('年卡'), findsNothing);
    expect(find.textContaining('免费试用'), findsNothing);
    expect(find.textContaining('€7/月'), findsOneWidget);
    fakeProService.products
        .insert(0, plan(ProSubscriptionService.yearlySubscriptionId, '€70'));
    fakeProService._priceController.add(null);
    await tester.pumpAndSettle();
    expect(find.textContaining('€70/年'), findsOneWidget);
    expect(find.text('免费试用 7 天'), findsOneWidget);
    await tester.ensureVisible(find.text('月卡'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('月卡'));
    await tester.pumpAndSettle();
    final monthly = find.textContaining('€7/月');
    await tester.ensureVisible(monthly);
    await tester.pumpAndSettle();
    await tester.tap(monthly);
    await tester.pump();
    expect(fakeProService.purchasedId,
        ProSubscriptionService.monthlySubscriptionId);
  });
}
