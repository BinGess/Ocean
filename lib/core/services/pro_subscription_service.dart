import 'dart:async';
import 'dart:convert';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import '../constants/app_constants.dart';
import '../../data/datasources/local/hive_database.dart';

/// Pro 订阅服务
/// 使用 in_app_purchase 接入 iOS StoreKit 真实订阅
class ProSubscriptionService {
  final HiveDatabase _database;
  final InAppPurchase _iap;

  static const monthlySubscriptionId = 'mindflow_pro_monthly';

  /// 年卡 ID 待 App Store Connect 最终确认。
  static const yearlySubscriptionId = 'mindflow_pro_yearly';
  static Duration? period(String id) => switch (id) {
        yearlySubscriptionId => const Duration(days: 365),
        monthlySubscriptionId => const Duration(days: 30),
        _ => null,
      };

  static const String _proStatusKey = 'pro_subscription_active';
  static const String _proExpiryKey = 'pro_subscription_expiry';
  static const String _proProductIdKey = 'pro_subscription_product_id';

  /// 关于页连点 Logo 解锁后，才显示 DEBUG 开关（持久化）
  static const String _debugMenuUnlockedKey = 'debug_menu_unlocked';

  /// DEBUG 模式：免订阅使用导出（仅内部测试）
  static const String _debugModeKey = 'app_debug_mode_enabled';

  final StreamController<bool> _statusController =
      StreamController<bool>.broadcast();
  final StreamController<void> _priceController =
      StreamController<void>.broadcast();
  StreamSubscription<List<PurchaseDetails>>? _purchaseSubscription;

  Future<void> _updates = Future.value();
  Completer<void>? _restoreEvent;

  Stream<bool> get statusStream => _statusController.stream;

  /// 价格信息更新时广播（加载成功或失败后触发，UI 可监听此 stream 刷新）
  Stream<void> get priceStream => _priceController.stream;

  /// 当前可用的商品信息（从 App Store 获取）
  final Map<String, ProductDetails> _products = {};
  ProductDetails? get productDetails =>
      _products[yearlySubscriptionId] ?? _products[monthlySubscriptionId];
  List<ProductDetails> get products => [
        for (final id in [yearlySubscriptionId, monthlySubscriptionId])
          if (_products.containsKey(id)) _products[id]!
      ];

  final _trials = <String, SK2SubscriptionPeriod>{};
  SK2SubscriptionPeriod? trialFor(String id) => _trials[id];

  static Future<SK2SubscriptionPeriod?> eligibleTrial(
    ProductDetails product, {
    Future<bool> Function(String) eligible =
        SK2Product.isIntroductoryOfferEligible,
  }) async {
    if (product is! AppStoreProduct2Details) return null;
    final offers = product.sk2Product.subscription?.promotionalOffers;
    final trial = offers
        ?.where((offer) =>
            offer.type == SK2SubscriptionOfferType.introductory &&
            offer.paymentMode == SK2SubscriptionOfferPaymentMode.freeTrial &&
            offer.period.value > 0 &&
            offer.periodCount > 0)
        .firstOrNull;
    if (trial == null) return null;
    try {
      if (await eligible(product.id).timeout(const Duration(seconds: 5))) {
        return SK2SubscriptionPeriod(
          value: trial.period.value * trial.periodCount,
          unit: trial.period.unit,
        );
      }
    } catch (_) {
      // Eligibility is optional. Never promise an unconfirmed trial.
    }
    return null;
  }

  Future<void> _loadTrial(ProductDetails product) async {
    final trial = await eligibleTrial(product);
    if (trial != null &&
        identical(_products[product.id], product) &&
        !_priceController.isClosed) {
      _trials[product.id] = trial;
      _priceController.add(null);
    }
  }

  /// IAP 是否可用
  bool _storeAvailable = false;
  bool get storeAvailable => _storeAvailable;

  /// 是否正在加载商品
  bool _loading = false;
  bool get loading => _loading;

  /// 购买/恢复过程中的错误信息
  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  ProSubscriptionService({required HiveDatabase database, InAppPurchase? store})
      : _database = database,
        _iap = store ?? InAppPurchase.instance;

  /// 初始化 IAP，监听购买流，加载商品信息
  Future<void> init() async {
    // 监听购买更新流
    _purchaseSubscription = _iap.purchaseStream.listen(
      (batch) {
        // StoreKit can deliver one callback per entitlement. Serialize Hive writes.
        _updates = _updates
            .then((_) => _onPurchaseUpdate(batch))
            .catchError(_purchaseError);
        if (batch.isEmpty ||
            batch.any((p) =>
                p.status == PurchaseStatus.restored ||
                p.status == PurchaseStatus.error)) {
          _signalRestore();
        }
      },
      onError: _purchaseError,
    );

    // 加载商品信息
    // Price fetches can stall offline and must not hold the first Flutter frame.
    unawaited(_loadProducts());
  }

  /// 从 App Store 加载商品信息（可被外部调用以重试）
  Future<void> _loadProducts() async {
    _loading = true;
    try {
      _products.clear();
      _trials.clear();
      _storeAvailable =
          await _iap.isAvailable().timeout(const Duration(seconds: 8));
      if (!_storeAvailable) return;
      final response = await _iap.queryProductDetails({
        monthlySubscriptionId,
        yearlySubscriptionId
      }).timeout(const Duration(seconds: 12));
      if (response.error != null) {
        debugPrint('[ProSubscription] Query products error: ${response.error}');
        return;
      }
      if (response.notFoundIDs.isNotEmpty) {
        debugPrint(
            '[ProSubscription] Products not found: ${response.notFoundIDs}');
      }
      for (final product in response.productDetails) {
        if (period(product.id) != null && product.price.trim().isNotEmpty) {
          _products[product.id] = product;
          unawaited(_loadTrial(product));
        }
      }
    } catch (e) {
      debugPrint('[ProSubscription] Load products failed: $e');
    } finally {
      _loading = false;
      if (!_priceController.isClosed) {
        _priceController.add(null); // 通知 UI 价格状态已更新（无论成功或失败）
      }
    }
  }

  /// 主动重新拉取价格（供 UI 在打开页面或点击重试时调用）
  Future<void> reloadProducts() async {
    if (_loading) return;

    await _loadProducts();
  }

  /// 当前是否为 Pro 用户（仅真实订阅，不含 DEBUG）
  bool get isPro {
    final active = _database.settingsBox.get(_proStatusKey) as bool? ?? false;
    if (!active) return false;

    final expiryStr = _database.settingsBox.get(_proExpiryKey) as String?;
    if (expiryStr == null) return false;

    final expiry = DateTime.tryParse(expiryStr);
    if (expiry == null) return false;

    return DateTime.now().isBefore(expiry);
  }

  /// 关于页已解锁 DEBUG 区域（连点 Logo 3 次）
  bool get debugMenuUnlocked =>
      _database.settingsBox.get(_debugMenuUnlockedKey) as bool? ?? false;

  Future<void> setDebugMenuUnlocked(bool value) async {
    await _database.settingsBox.put(_debugMenuUnlockedKey, value);
  }

  /// DEBUG 模式开启时，导出等同 Pro，无需购买
  bool get isDebugModeEnabled =>
      _database.settingsBox.get(_debugModeKey) as bool? ?? false;

  Future<void> setDebugModeEnabled(bool value) async {
    await _database.settingsBox.put(_debugModeKey, value);
  }

  /// 是否可使用 Pro 限定功能（真实订阅或 DEBUG）
  bool get hasProFeatureAccess =>
      isPro || isDebugModeEnabled || (kDebugMode && EnvConfig.isMockProEnabled);

  /// 发起购买
  Future<bool> purchase({String? productId}) async {
    _errorMessage = null;

    if (!_storeAvailable) {
      _errorMessage = 'Store not available';
      return false;
    }

    final selected = productId == null ? productDetails : _products[productId];
    if (selected == null) {
      _errorMessage = 'product_not_available';
      return false;
    }
    final purchaseParam = PurchaseParam(productDetails: selected);
    try {
      // 自动续期订阅使用 buyNonConsumable
      final started = await _iap.buyNonConsumable(purchaseParam: purchaseParam);
      if (!started) {
        _errorMessage = 'Purchase could not be initiated';
        return false;
      }
      return true; // 购买流程已发起，结果通过 purchaseStream 回调
    } catch (e) {
      _errorMessage = e.toString();
      debugPrint('[ProSubscription] Purchase failed: $e');
      return false;
    }
  }

  void _signalRestore() {
    final event = _restoreEvent;
    if (event != null && !event.isCompleted) event.complete();
  }

  void _purchaseError(Object error) {
    _errorMessage = 'purchase_update_failed';
    _signalRestore();
    if (!_statusController.isClosed) _statusController.add(false);
    debugPrint(
        '[ProSubscription] Purchase update failed: ${error.runtimeType}');
  }

  /// StoreKit 2 dispatches callbacks asynchronously and sends no batch for
  /// empty entitlements. Bound only the wait for a callback, never Hive writes.
  Future<void> restorePurchases() async {
    if (_restoreEvent != null) return;
    final event = _restoreEvent = Completer<void>();
    _errorMessage = null;
    try {
      await _iap.restorePurchases();
      await event.future.timeout(const Duration(seconds: 2), onTimeout: () {});
    } catch (e) {
      _purchaseError(e);
    } finally {
      await _updates;
      _restoreEvent = null;
    }
  }

  /// 处理购买更新回调
  Future<void> _onPurchaseUpdate(
      List<PurchaseDetails> purchaseDetailsList) async {
    for (final purchase in purchaseDetailsList) {
      debugPrint(
          '[ProSubscription] Purchase update: ${purchase.productID} - ${purchase.status}');

      switch (purchase.status) {
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          await _verifyAndActivate(purchase);
          break;
        case PurchaseStatus.error:
          _errorMessage = purchase.error?.message ?? 'Unknown error';
          _statusController.add(false);
          debugPrint(
              '[ProSubscription] Purchase error: ${purchase.error?.message}');
          break;
        case PurchaseStatus.canceled:
          _statusController.add(false);
          debugPrint('[ProSubscription] Purchase canceled');
          break;
        case PurchaseStatus.pending:
          debugPrint('[ProSubscription] Purchase pending');
          break;
      }

      // 完成交易（必须调用，否则 iOS 会反复弹出购买确认）
      if (purchase.pendingCompletePurchase) {
        await _iap.completePurchase(purchase);
      }
    }
  }

  static DateTime? _storeDate(Object? raw) {
    final value = raw?.toString().trim();
    if (value == null || value.isEmpty) return null;
    // StoreKit 1 uses epoch milliseconds. StoreKit 2 uses local
    // yyyy-MM-dd HH:mm:ss, also accepted by the ISO 8601 parser.
    final millis = int.tryParse(value);
    if (millis != null && value.length != 8) {
      if (millis.abs() > 8640000000000000) return null;
      return DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true);
    }
    return DateTime.tryParse(value);
  }

  static Map<String, dynamic> _transaction(PurchaseDetails purchase) {
    if (purchase is SK2PurchaseDetails) {
      try {
        final json =
            jsonDecode(purchase.verificationData.localVerificationData);
        if (json is Map<String, dynamic>) return json;
      } on FormatException {
        // Older plugin versions may provide only transactionDate.
      }
    }
    return const {};
  }

  /// StoreKit 2 supplies the verified transaction's actual expiry, including
  /// trials and calendar-month renewals. Estimate only for missing metadata.
  Future<void> _verifyAndActivate(PurchaseDetails purchase) async {
    final duration = period(purchase.productID);
    if (duration == null) return;
    try {
      final transaction = _transaction(purchase);
      if (transaction['revocationDate'] != null ||
          transaction['isUpgraded'] == true ||
          (transaction['productId'] ?? purchase.productID) !=
              purchase.productID) {
        return;
      }
      final purchasedAt = _storeDate(transaction['purchaseDate']) ??
          _storeDate(purchase.transactionDate);
      var expiry =
          _storeDate(transaction['expiresDate']) ?? purchasedAt?.add(duration);
      if (expiry == null && purchase.status == PurchaseStatus.restored) {
        // Do not restart the subscription from today when replaying a restore.
        if (purchase is SK2PurchaseDetails && purchase.purchaseID != null) {
          final history = await SK2Transaction.transactions();
          final match = history
              .where((t) =>
                  t.id == purchase.purchaseID &&
                  t.productId == purchase.productID)
              .firstOrNull;
          expiry = _storeDate(match?.expirationDate) ??
              _storeDate(match?.purchaseDate)?.add(duration);
        }
        if (expiry == null) {
          throw const FormatException('Missing subscription dates');
        }
      }
      expiry ??= DateTime.now().add(duration);
      final old = DateTime.tryParse(
          _database.settingsBox.get(_proExpiryKey) as String? ?? '');
      if (!expiry.isAfter(DateTime.now()) ||
          (isPro && old != null && old.isAfter(expiry))) {
        return;
      }
      await _activateSubscription(
        productId: purchase.productID,
        expiry: expiry.toUtc(),
      );
    } catch (e) {
      _purchaseError(e);
    }
  }

  /// 激活 Pro 订阅
  Future<void> _activateSubscription({
    required String productId,
    required DateTime expiry,
  }) async {
    await _database.settingsBox.put(_proStatusKey, true);
    await _database.settingsBox.put(_proExpiryKey, expiry.toIso8601String());
    await _database.settingsBox.put(_proProductIdKey, productId);
    _trials.clear();
    if (!_statusController.isClosed) _statusController.add(true);
    debugPrint('[ProSubscription] Activated until ${expiry.toIso8601String()}');
  }

  void dispose() {
    _purchaseSubscription?.cancel();
    _statusController.close();
    _priceController.close();
  }
}
