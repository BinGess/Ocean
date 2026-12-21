import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../network/ocean_api_client.dart';
import 'icloud_sync_service.dart';
import 'ocean_account_cache_service.dart';
import 'ocean_record_ownership_service.dart';
import 'ocean_sync_service.dart';
import 'pending_sync_tracker.dart';

enum SessionExpiryNotice { none, pending, dismissed }

class OceanAccountDataRefreshService {
  final StreamController<void> _controller = StreamController<void>.broadcast();

  /// 通用数据变化（登录、退出、账号切换等）
  Stream<void> get changes => _controller.stream;

  final _expiry = ValueNotifier(SessionExpiryNotice.none);
  ValueListenable<SessionExpiryNotice> get expiryNotice => _expiry;

  void dismissExpiryNotice() {
    if (_expiry.value == SessionExpiryNotice.pending) {
      _expiry.value = SessionExpiryNotice.dismissed;
    }
  }

  void notifyAuthenticated() => _expiry.value = SessionExpiryNotice.none;

  // In-flight local cache writes can check whether their data is still current.
  int _revision = 0;
  int get revision => _revision;

  void notifyChanged() {
    _revision++;
    if (!_controller.isClosed) {
      _controller.add(null);
    }
  }

  /// Token 刷新失败，session 已强制失效。同时触发 changes，让各页面也感知到。
  void notifySessionExpired() {
    if (_expiry.value != SessionExpiryNotice.none) return;
    _expiry.value = SessionExpiryNotice.pending;
    notifyChanged();
  }

  void dispose() {
    _controller.close();
    _expiry.dispose();
  }
}

class OceanLocalMigrationException implements Exception {
  const OceanLocalMigrationException(this.message, [this.cause]);

  final String message;
  final Object? cause;

  @override
  String toString() => message;
}

class OceanAccountService {
  OceanAccountService({
    required OceanAccountApi api,
    required OceanAccountSyncService syncService,
    required OceanAccountCacheService cacheService,
    required OceanAccountDataRefreshService refreshService,
    ICloudSyncService? iCloudSyncService,
    OceanRecordOwnershipService? ownershipService,
    PendingSyncTracker? pendingSync,
    Future<void> Function()? clearLocalData,
  })  : _api = api,
        _syncService = syncService,
        _cacheService = cacheService,
        _refreshService = refreshService,
        _iCloudSyncService = iCloudSyncService,
        _ownershipService = ownershipService,
        _pendingSync = pendingSync,
        _clearLocalData = clearLocalData ?? (() async {});

  final OceanAccountApi _api;
  final OceanAccountSyncService _syncService;
  final OceanAccountCacheService _cacheService;
  final OceanAccountDataRefreshService _refreshService;
  final ICloudSyncService? _iCloudSyncService;
  final OceanRecordOwnershipService? _ownershipService;
  final PendingSyncTracker? _pendingSync;
  final Future<void> Function() _clearLocalData;

  bool _isFlushingPending = false;
  CancelToken? _startupToken;
  Future<void>? _startupTask;

  /// 先停止旧会话的下载，等正在落盘的那一条写完，再更改账户归属。
  Future<void> cancelStartupRestore() async {
    _startupToken?.cancel();
    await _startupTask;
  }

  Future<bool> get isSignedIn => _api.isSignedIn;

  Future<String?> get currentUserId => _api.currentUserId;

  Future<String?> get currentEmail => _api.currentEmail;

  Future<String?> get currentPhone => _api.currentPhone;

  Future<String?> get currentAccountKey => _api.currentAccountKey;

  Future<OceanAuthTokens> login({
    required String email,
    required String password,
  }) async {
    await cancelStartupRestore();
    final tokens = await _api.login(email: email, password: password);
    await _trySyncAfterAuth('login');
    return tokens;
  }

  Future<void> sendSmsCode({required String phone}) {
    return _api.sendSmsCode(phone: phone);
  }

  Future<OceanAuthTokens> loginWithSms({
    required String phone,
    required String code,
  }) async {
    await cancelStartupRestore();
    final tokens = await _api.loginWithSms(phone: phone, code: code);
    await _trySyncAfterAuth('sms login');
    return tokens;
  }

  Future<OceanAuthTokens> register({
    required String email,
    required String password,
    String? nickname,
  }) async {
    await cancelStartupRestore();
    final tokens = await _api.register(
      email: email,
      password: password,
      nickname: nickname,
    );
    await _trySyncAfterAuth('register');
    return tokens;
  }

  Future<bool> restoreSignedInSession() async {
    if (!await _api.isSignedIn) return false;
    await _syncActiveAccount();
    await _disableICloudBackupForAccountSync('restore signed-in session');
    final token = _startupToken = CancelToken();
    _startupTask = _restoreStartupData(token).whenComplete(() {
      if (identical(_startupToken, token)) {
        _startupToken = null;
        _startupTask = null;
      }
    });
    return true;
  }

  Future<void> _restoreStartupData(CancelToken token) async {
    try {
      await _syncService.restoreSnapshot(cancelToken: token);
      if (!token.isCancelled) _refreshService.notifyChanged();
    } catch (error) {
      if (token.isCancelled) return;
      debugPrint(
          'OceanAccountService: restore signed-in session failed: $error');
    }
    if (token.isCancelled) return;
    unawaited(flushPendingLocalData());
  }

  /// 补推「待同步」的本地记录。
  ///
  /// 触发时机：启动恢复会话、回到前台。仅在已登录、且确有待同步数据
  /// （或首次升级回填）时才推送，避免无谓的全量重推。
  /// server-first 写入失败会留下 pending 标记，这里统一补推并清标。
  Future<void> flushPendingLocalData() async {
    final tracker = _pendingSync;
    if (tracker == null || _isFlushingPending) return;
    _isFlushingPending = true;
    try {
      if (!await _api.isSignedIn) return;
      if (!tracker.shouldRunBackfill && !tracker.hasPending) return;
      await _syncService.pushAllLocalData();
      await tracker.clear();
      await tracker.markBackfillDone();
      _refreshService.notifyChanged();
    } catch (error) {
      debugPrint(
          'OceanAccountService: flush pending local data failed: $error');
    } finally {
      _isFlushingPending = false;
    }
  }

  Future<void> logout() async {
    await cancelStartupRestore();
    await _api.logout();
    _refreshService.dismissExpiryNotice();
    await _ownershipService?.detachActiveAccountDataToLocal();
    await _ownershipService?.clearActiveAccount();
    await _cacheService.hideAccountCache();
    _refreshService.notifyChanged();
  }

  /// Permanently deletes the account on the server, wipes all local data,
  /// and clears auth tokens. Throws on server error (so the caller can
  /// show an error message before proceeding).
  Future<void> deleteAccount() async {
    await cancelStartupRestore();
    await _api.deleteAccount();
    _refreshService.dismissExpiryNotice();
    await _clearLocalData();
    await _ownershipService?.clearActiveAccount();
    await _cacheService.hideAccountCache();
    _refreshService.notifyChanged();
  }

  Future<void> retryLocalMigration() async {
    if (!await _api.isSignedIn) {
      throw const OceanAuthException('Missing access token');
    }
    await _completeLocalMigration('retry local migration');
  }

  Future<void> _trySyncAfterAuth(String action) async {
    // 凭证已保存；即使同步尚未完成，旧的过期提示也不再适用。
    _refreshService.notifyAuthenticated();
    await _syncActiveAccount();
    await _disableICloudBackupForAccountSync(action);
    await _completeLocalMigration(action);
  }

  Future<void> _syncActiveAccount() async {
    final accountKey = await _api.currentAccountKey;
    if (accountKey == null || accountKey.isEmpty) return;
    await _ownershipService?.setActiveAccount(accountKey);
  }

  Future<void> _completeLocalMigration(String action) async {
    var localMigrationSucceeded = true;
    Object? localMigrationError;
    try {
      // 整体限时 60 秒：防止 _pushLocalDataInSmallBatches 按记录逐条上传
      // 时每条都等待超时，导致界面长时间卡在"正在登录并恢复数据..."。
      await _syncService.pushAllLocalData().timeout(
            const Duration(seconds: 60),
          );
    } catch (error) {
      localMigrationSucceeded = false;
      localMigrationError = error;
      debugPrint('OceanAccountService: $action local migration failed: $error');
    }

    if (!localMigrationSucceeded) {
      throw OceanLocalMigrationException(
        '本机数据上传失败。验证码已经通过，请不要重新获取验证码，稍后直接点登录重试上传。',
        localMigrationError,
      );
    }

    // 本地数据已安全上传，pending 标记可清空（登录即全量推送）。
    await _pendingSync?.clear();
    await _pendingSync?.markBackfillDone();

    // 本地数据已安全上传，立即通知各页面刷新并放行登录流程，
    // 让用户直接进入主界面，无需继续等待快照下载。
    _refreshService.notifyChanged();

    // 在后台拉取服务端全量快照（合并其他设备的变更）。
    // 完成后再次 notifyChanged()，各页面会自动更新至最新状态。
    // 此处故意不 await，避免阻塞登录页面的跳转。
    unawaited(
      _syncService
          .restoreSnapshot()
          .timeout(const Duration(seconds: 30))
          .then((_) => _refreshService.notifyChanged())
          .catchError((Object error) {
        debugPrint(
            'OceanAccountService: $action snapshot restore in background failed: $error');
      }),
    );
  }

  Future<void> _disableICloudBackupForAccountSync(String action) async {
    final service = _iCloudSyncService;
    if (service == null || !await service.isEnabled) return;
    try {
      await service.setEnabled(false);
    } catch (error) {
      debugPrint(
          'OceanAccountService: $action failed to disable iCloud backup: $error');
    }
  }
}
