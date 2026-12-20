import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:mindflow/core/services/pro_subscription_service.dart';
import 'package:mindflow/data/datasources/local/hive_database.dart';

class _Store extends Fake implements InAppPurchase {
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

void main() {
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
