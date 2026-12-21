import 'dart:async';
import 'dart:convert';

import 'package:hive_flutter/hive_flutter.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:mindflow/core/services/pro_subscription_service.dart';
import 'package:mindflow/data/datasources/local/hive_database.dart';

class _Store extends Fake implements InAppPurchase {
  final updates = StreamController<List<PurchaseDetails>>.broadcast();
  List<PurchaseDetails> restored = [];
  final completed = <PurchaseDetails>[];

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => updates.stream;

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {
    Timer.run(() => updates.add(restored));
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {
    completed.add(purchase);
  }

  bool available = false;
  bool fail = false;
  Set<String> requested = {};
  String? purchased;
  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<ProductDetailsResponse> queryProductDetails(
      Set<String> identifiers) async {
    requested = identifiers;
    if (fail) throw StateError('offline');
    return ProductDetailsResponse(productDetails: [
      for (final id in [...identifiers, 'other'])
        ProductDetails(
            id: id,
            title: id,
            description: '',
            price: id.endsWith('yearly') ? '€80' : '€8',
            rawPrice: 8,
            currencyCode: 'EUR')
    ], notFoundIDs: []);
  }

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async {
    purchased = purchaseParam.productDetails.id;
    return true;
  }
}

class _Settings extends Fake implements Box<dynamic> {
  final _entries = <dynamic, dynamic>{};
  @override
  dynamic get(dynamic key, {dynamic defaultValue}) =>
      _entries[key] ?? defaultValue;

  @override
  Future<void> put(dynamic key, dynamic value) async {
    await Future<void>.delayed(Duration.zero);
    _entries[key] = value;
  }
}

const monthly = ProSubscriptionService.monthlySubscriptionId;
const yearly = ProSubscriptionService.yearlySubscriptionId;

SK2PurchaseDetails transaction(
  String id,
  String? date, {
  PurchaseStatus status = PurchaseStatus.restored,
  Map<String, dynamic> metadata = const {},
}) =>
    SK2PurchaseDetails(
      productID: id,
      purchaseID: null,
      transactionDate: date,
      status: status,
      verificationData: PurchaseVerificationData(
        localVerificationData: jsonEncode(metadata),
        serverVerificationData: '',
        source: 'app_store',
      ),
    );

void main() {
  group('StoreKit transactions', () {
    late _Store store;
    late _Settings settings;
    late ProSubscriptionService service;
    final start = DateTime.now().subtract(const Duration(days: 1));
    final local = DateTime(start.year, start.month, start.day, 12, 10, 30);
    final formatted = local.toString().split('.').first;
    DateTime expiry() =>
        DateTime.parse(settings.get('pro_subscription_expiry') as String);

    setUp(() async {
      store = _Store();
      settings = _Settings();
      service = ProSubscriptionService(
          database: HiveDatabase()..settingsBox = settings, store: store);
      addTearDown(store.updates.close);
      addTearDown(service.dispose);
      await service.init();
    });

    for (final plan in {monthly: 30, yearly: 365}.entries) {
      for (final status in [
        PurchaseStatus.purchased,
        PurchaseStatus.restored
      ]) {
        test('${plan.key} ${status.name} accepts local StoreKit 2 time',
            () async {
          final item = transaction(plan.key, formatted, status: status);
          if (status == PurchaseStatus.restored) {
            store.restored = [item];
            await service.restorePurchases();
            expect(store.completed, isEmpty);
          } else {
            final active = service.statusStream.first;
            store.updates.add([item]);
            expect(await active, isTrue);
            await Future<void>.delayed(Duration.zero);
            expect(store.completed, [item]);
          }
          expect(service.isPro, isTrue);
          expect(settings.get('pro_subscription_product_id'), plan.key);
          expect(expiry(), local.toUtc().add(Duration(days: plan.value)));
        });
      }
    }

    for (final date in [
      local.millisecondsSinceEpoch.toString(),
      local.toUtc().toIso8601String()
    ]) {
      test('restore accepts $date', () async {
        store.restored = [transaction(monthly, date)];
        await service.restorePurchases();
        expect(expiry(), local.toUtc().add(const Duration(days: 30)));
      });
    }

    test(
        'uses verified dates when the display date is invalid and keeps longer entitlement',
        () async {
      final end = local.add(const Duration(days: 100));
      store.restored = [
        transaction(yearly, 'invalid',
            metadata: {'expiresDate': end.millisecondsSinceEpoch}),
        transaction(monthly, formatted),
      ];
      await service.restorePurchases();
      expect(expiry(), end.toUtc());
      expect(settings.get('pro_subscription_product_id'), yearly);
    });

    test('missing transactionDate falls back to JSON purchaseDate', () async {
      store.restored = [
        transaction(monthly, null,
            metadata: {'purchaseDate': local.millisecondsSinceEpoch})
      ];
      await service.restorePurchases();
      expect(expiry(), local.toUtc().add(const Duration(days: 30)));
    });

    test('unreadable restore is retryable and grants no invented term',
        () async {
      store.restored = [transaction(yearly, 'invalid')];
      await service.restorePurchases();
      expect(service.errorMessage, isNotNull);
      expect(service.isPro, isFalse);
      store.restored = [transaction(yearly, formatted)];
      await service.restorePurchases();
      expect(service.errorMessage, isNull);
      expect(service.isPro, isTrue);
    });

    test('expired, revoked and unrelated products cannot grant access',
        () async {
      store.restored = [
        transaction(yearly, formatted,
            metadata: {'expiresDate': local.millisecondsSinceEpoch}),
        transaction(monthly, formatted,
            metadata: {'revocationDate': local.millisecondsSinceEpoch}),
        transaction('unknown', formatted),
      ];
      await service.restorePurchases();
      expect(service.isPro, isFalse);
    });
  });

  test('only eligible free introductory periods can be advertised', () async {
    const period =
        SK2SubscriptionPeriod(value: 1, unit: SK2SubscriptionPeriodUnit.week);
    ProductDetails product(SK2SubscriptionOfferPaymentMode mode) =>
        AppStoreProduct2Details.fromSK2Product(SK2Product(
          id: monthly,
          displayName: 'Pro',
          displayPrice: '€8',
          description: '',
          price: 8,
          type: SK2ProductType.autoRenewable,
          priceLocale: SK2PriceLocale(currencyCode: 'EUR', currencySymbol: '€'),
          subscription: SK2SubscriptionInfo(
              subscriptionGroupID: 'pro',
              subscriptionPeriod: period,
              promotionalOffers: [
                SK2SubscriptionOffer(
                    price: 0,
                    type: SK2SubscriptionOfferType.introductory,
                    period: period,
                    periodCount: 2,
                    paymentMode: mode)
              ]),
        ));
    final free = product(SK2SubscriptionOfferPaymentMode.freeTrial);
    final trial = await ProSubscriptionService.eligibleTrial(free,
        eligible: (id) async => id == monthly);
    expect(trial?.value, 2);
    expect(trial?.unit, SK2SubscriptionPeriodUnit.week);
    expect(
        await ProSubscriptionService.eligibleTrial(free,
            eligible: (_) async => false),
        isNull);
    expect(
        await ProSubscriptionService.eligibleTrial(free,
            eligible: (_) async => throw StateError('offline')),
        isNull);
    expect(
        await ProSubscriptionService.eligibleTrial(
            product(SK2SubscriptionOfferPaymentMode.payAsYouGo),
            eligible: (_) async => true),
        isNull);
  });

  test(
      'load both store products, buy only the selected SKU, and clear stale prices on failure',
      () async {
    final store = _Store();
    final service =
        ProSubscriptionService(database: HiveDatabase(), store: store);
    addTearDown(service.dispose);
    await service.reloadProducts();
    expect(service.products, isEmpty);
    expect(await service.purchase(), isFalse);
    store.available = true;
    await service.reloadProducts();
    expect(store.requested, {'mindflow_pro_monthly', 'mindflow_pro_yearly'});
    expect(service.products.map((p) => p.price), ['€80', '€8']);
    for (final id in store.requested) {
      expect(await service.purchase(productId: id), isTrue);
      expect(store.purchased, id);
    }
    expect(await service.purchase(productId: 'other'), isFalse);
    store.fail = true;
    final updated = service.priceStream.first;
    await service.reloadProducts();
    await updated;
    expect(service.loading, isFalse);
    expect(service.products, isEmpty);
    expect(await service.purchase(productId: 'mindflow_pro_yearly'), isFalse);
    store.fail = false;
    await service.reloadProducts();
    expect(service.products, hasLength(2));
  });
}
