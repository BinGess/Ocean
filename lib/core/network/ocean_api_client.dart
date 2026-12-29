import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../constants/app_constants.dart';

class OceanAuthTokens {
  const OceanAuthTokens({
    required this.accessToken,
    required this.refreshToken,
    this.userId,
    this.email,
    this.phone,
  });

  final String accessToken;
  final String refreshToken;
  final String? userId;
  final String? email;
  final String? phone;
}

abstract class OceanTokenStore {
  Future<OceanAuthTokens?> readTokens();
  Future<void> saveTokens(OceanAuthTokens tokens);
  Future<void> clear();
}

abstract class OceanAccountApi {
  Future<bool> get isSignedIn;
  Future<String?> get currentUserId;
  Future<String?> get currentEmail;
  Future<String?> get currentPhone;
  Future<String?> get currentAccountKey;
  Future<OceanAuthTokens> register({
    required String email,
    required String password,
    String? nickname,
  });
  Future<OceanAuthTokens> login({
    required String email,
    required String password,
  });
  Future<void> sendSmsCode({required String phone});
  Future<OceanAuthTokens> loginWithSms({
    required String phone,
    required String code,
  });
  Future<void> logout();
  Future<void> deleteAccount();
}

class OceanSecureTokenStore implements OceanTokenStore {
  OceanSecureTokenStore({
    FlutterSecureStorage? storage,
  }) : _storage = storage ?? const FlutterSecureStorage();

  static const _accessTokenKey = 'ocean_access_token';
  static const _refreshTokenKey = 'ocean_refresh_token';
  static const _userIdKey = 'ocean_account_user_id';
  static const _emailKey = 'ocean_account_email';
  static const _phoneKey = 'ocean_account_phone';

  final FlutterSecureStorage _storage;

  @override
  Future<OceanAuthTokens?> readTokens() async {
    final accessToken = await _storage.read(key: _accessTokenKey);
    final refreshToken = await _storage.read(key: _refreshTokenKey);
    if (accessToken == null || refreshToken == null) return null;
    return OceanAuthTokens(
      accessToken: accessToken,
      refreshToken: refreshToken,
      userId: await _storage.read(key: _userIdKey),
      email: await _storage.read(key: _emailKey),
      phone: await _storage.read(key: _phoneKey),
    );
  }

  @override
  Future<void> saveTokens(OceanAuthTokens tokens) async {
    await _storage.write(key: _accessTokenKey, value: tokens.accessToken);
    await _storage.write(key: _refreshTokenKey, value: tokens.refreshToken);
    final userId = tokens.userId;
    if (userId == null || userId.isEmpty) {
      await _storage.delete(key: _userIdKey);
    } else {
      await _storage.write(key: _userIdKey, value: userId);
    }
    final email = tokens.email;
    if (email == null || email.isEmpty) {
      await _storage.delete(key: _emailKey);
    } else {
      await _storage.write(key: _emailKey, value: email);
    }
    final phone = tokens.phone;
    if (phone == null || phone.isEmpty) {
      await _storage.delete(key: _phoneKey);
    } else {
      await _storage.write(key: _phoneKey, value: phone);
    }
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: _accessTokenKey);
    await _storage.delete(key: _refreshTokenKey);
    await _storage.delete(key: _userIdKey);
    await _storage.delete(key: _emailKey);
    await _storage.delete(key: _phoneKey);
  }
}

abstract class OceanSyncApi {
  Future<Map<String, dynamic>> getSnapshot({CancelToken? cancelToken});
  Future<Map<String, dynamic>> pushData({
    Map<String, dynamic>? profile,
    List<Map<String, dynamic>> records = const [],
    List<Map<String, dynamic>> dailySummaries = const [],
    List<Map<String, dynamic>> dailyMoods = const [],
    List<Map<String, dynamic>> insightReports = const [],
    List<Map<String, dynamic>> weeklyInsights = const [],
  });
  Future<Map<String, dynamic>> pushRecords(List<Map<String, dynamic>> records);
  Future<Map<String, dynamic>> pull({required String cursor});
}

abstract class OceanRecordsApi {
  Future<bool> get isSignedIn;
  Future<Map<String, dynamic>> listRecords();
  Future<Map<String, dynamic>> createRecord(Map<String, dynamic> record);
  Future<Map<String, dynamic>> updateRecord(
    String id,
    Map<String, dynamic> record,
  );
  Future<Map<String, dynamic>> deleteRecord(String id);
}

abstract class OceanUserDataApi {
  Future<bool> get isSignedIn;
  Future<Map<String, dynamic>> updateProfile(Map<String, dynamic> profile);
  Future<Map<String, dynamic>> updateDailyMood(
    String date,
    Map<String, dynamic> mood,
  );
  Future<Map<String, dynamic>> updateDailySummary(
    String date,
    Map<String, dynamic> summary,
  );
  Future<Map<String, dynamic>> upsertReport({
    required String periodType,
    required String periodKey,
    required Map<String, dynamic> report,
  });
}

abstract class OceanAnalysisApi {
  /// 获取周分析数据
  /// [startDate] / [endDate] 格式 YYYY-MM-DD，由客户端按本地时区计算
  Future<Map<String, dynamic>> getWeeklyAnalysis({
    required String startDate,
    required String endDate,
  });

  /// 获取情绪长期趋势
  Future<Map<String, dynamic>> getEmotionTrend({
    required String startDate,
    required String endDate,
    String granularity = 'week',
    int topN = 5,
  });
}

abstract class OceanDeviceApi {
  /// 向服务端注册设备推送 Token（需要已登录）
  Future<void> registerDeviceToken(String token, {String platform});
}

abstract class OceanSarahLettersApi {
  Future<Map<String, dynamic>> listSarahLetters();

  Future<Map<String, dynamic>> ensureSarahWelcomeLetter();

  Future<Map<String, dynamic>> migrateLegacySarahLetters(
    List<Map<String, dynamic>> letters,
  );

  Future<Map<String, dynamic>> updateSarahLetter(
    String id,
    Map<String, dynamic> data,
  );

  Future<void> deleteSarahLetter(String id);
}

class OceanApiClient
    implements
        OceanAccountApi,
        OceanSyncApi,
        OceanRecordsApi,
        OceanUserDataApi,
        OceanSarahLettersApi,
        OceanAnalysisApi,
        OceanDeviceApi {
  OceanApiClient({
    required this.tokenStore,
    this.onSessionExpired,
    String Function()? preferredLanguage,
    Dio? dio,
    String? baseUrl,
  }) : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: baseUrl ?? EnvConfig.oceanApiBaseUrl,
                connectTimeout: AppConstants.apiTimeout,
                receiveTimeout: AppConstants.apiTimeout,
              ),
            ) {
    if (preferredLanguage != null) {
      _dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
        options.headers['Accept-Language'] = preferredLanguage();
        handler.next(options);
      }));
    }
    final resolvedBaseUrl = baseUrl ?? _dio.options.baseUrl;
    if (_dio.options.baseUrl.isEmpty) {
      _dio.options.baseUrl = resolvedBaseUrl.isNotEmpty
          ? resolvedBaseUrl
          : EnvConfig.oceanApiBaseUrl;
    }
  }

  final OceanTokenStore tokenStore;

  /// Refresh Token 失效时的回调（由 DI 层注入）。
  /// 在回调触发前，tokenStore 已被清空，isSignedIn 已变为 false。
  final void Function()? onSessionExpired;

  final Dio _dio;

  /// 进行中的刷新（单飞）。并发的 401 共享同一次刷新结果，
  /// 避免多个请求各自拿同一个一次性 refreshToken 去刷、互相把对方刷废。
  Future<OceanAuthTokens>? _refreshInFlight;
  int _sessionGeneration = 0;
  Future<void> _tokenWrites = Future.value();

  // Keychain 的多项写入不能与迟到的刷新/清除操作交错。
  Future<void> _writeSession(Future<void> Function() write) {
    final next = _tokenWrites.then((_) => write());
    _tokenWrites = next.catchError((Object _) {});
    return next;
  }

  Future<void> _endSession(int generation, {bool expired = false}) =>
      _writeSession(() async {
        if (_sessionGeneration != generation) return;
        await tokenStore.clear();
        _sessionGeneration++;
        _refreshInFlight = null;
        if (expired) onSessionExpired?.call();
      });

  @override
  Future<bool> get isSignedIn async => (await tokenStore.readTokens()) != null;

  @override
  Future<String?> get currentUserId async =>
      (await tokenStore.readTokens())?.userId;

  @override
  Future<String?> get currentEmail async =>
      (await tokenStore.readTokens())?.email;

  @override
  Future<String?> get currentPhone async =>
      (await tokenStore.readTokens())?.phone;

  @override
  Future<String?> get currentAccountKey async {
    final tokens = await tokenStore.readTokens();
    return tokens?.userId ?? tokens?.phone ?? tokens?.email;
  }

  @override
  Future<OceanAuthTokens> register({
    required String email,
    required String password,
    String? nickname,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/auth/register',
        data: {
          'email': email,
          'password': password,
          if (nickname != null && nickname.trim().isNotEmpty)
            'nickname': nickname.trim(),
        },
      );
      return await _saveAuthResponse(response.data, email);
    } on DioException catch (error) {
      throw OceanApiException.fromDio(error);
    }
  }

  @override
  Future<OceanAuthTokens> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/auth/login',
        data: {
          'email': email,
          'password': password,
        },
      );
      return await _saveAuthResponse(response.data, email);
    } on DioException catch (error) {
      throw OceanApiException.fromDio(error);
    }
  }

  @override
  Future<void> sendSmsCode({required String phone}) async {
    try {
      await _dio.post<Map<String, dynamic>>(
        '/auth/sms/send-code',
        data: {'phone': phone},
      );
    } on DioException catch (error) {
      throw OceanApiException.fromDio(error);
    }
  }

  @override
  Future<OceanAuthTokens> loginWithSms({
    required String phone,
    required String code,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/auth/sms/login',
        data: {
          'phone': phone,
          'code': code,
        },
      );
      return await _saveAuthResponse(response.data, null);
    } on DioException catch (error) {
      throw OceanApiException.fromDio(error);
    }
  }

  /// 单飞刷新：同一时刻只跑一个刷新，并发调用复用同一个 Future。
  /// 服务端对 refreshToken 做了一次性轮换，必须串行化，否则并发刷新会
  /// 用同一个旧 token 各刷各的，导致后到的请求触发「登录已过期」。
  Future<OceanAuthTokens> refresh() {
    final existing = _refreshInFlight;
    if (existing != null) return existing;

    final future = _doRefresh();
    _refreshInFlight = future;
    return future.whenComplete(() {
      // 仅清除指向自己的那次，避免清掉随后启动的新刷新。
      if (identical(_refreshInFlight, future)) {
        _refreshInFlight = null;
      }
    });
  }

  Future<OceanAuthTokens> _doRefresh() async {
    final generation = _sessionGeneration;
    final current = await tokenStore.readTokens();
    final refreshToken = current?.refreshToken;
    if (refreshToken == null || refreshToken.isEmpty) {
      throw const OceanAuthException('Missing refresh token');
    }
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refreshToken': refreshToken},
      );
      return await _saveAuthResponse(response.data, current?.email,
          refreshGeneration: generation);
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      if (status == 401 || status == 403) {
        await _endSession(generation, expired: true);
      }
      throw OceanApiException.fromDio(error);
    }
  }

  @override
  Future<void> logout() async {
    final generation = _sessionGeneration;
    final current = await tokenStore.readTokens();
    final refreshToken = current?.refreshToken;
    if (refreshToken != null && refreshToken.isNotEmpty) {
      try {
        await _authorizedRequest<void>(
          () => _dio.post<void>(
            '/auth/logout',
            data: {'refreshToken': refreshToken},
          ),
        );
      } catch (_) {
        // Local logout must still clear tokens when the remote session is gone.
      }
    }
    await _endSession(generation);
  }

  @override
  Future<void> deleteAccount() async {
    final generation = _sessionGeneration;
    await _authorizedRequest<dynamic>(
      () => _dio.delete<dynamic>('/auth/account'),
    );
    await _endSession(generation);
  }

  @override
  Future<Map<String, dynamic>> getSnapshot({CancelToken? cancelToken}) async {
    final response = await _authorizedRequest<Map<String, dynamic>>(
      () => _dio.get<Map<String, dynamic>>('/sync/snapshot',
          cancelToken: cancelToken),
    );
    return Map<String, dynamic>.from(response.data ?? const {});
  }

  @override
  Future<Map<String, dynamic>> pushData({
    Map<String, dynamic>? profile,
    List<Map<String, dynamic>> records = const [],
    List<Map<String, dynamic>> dailySummaries = const [],
    List<Map<String, dynamic>> dailyMoods = const [],
    List<Map<String, dynamic>> insightReports = const [],
    List<Map<String, dynamic>> weeklyInsights = const [],
  }) async {
    final payload = <String, dynamic>{
      if (profile != null) 'profile': profile,
      if (records.isNotEmpty) 'records': records,
      if (dailySummaries.isNotEmpty) 'dailySummaries': dailySummaries,
      if (dailyMoods.isNotEmpty) 'dailyMoods': dailyMoods,
      if (insightReports.isNotEmpty) 'insightReports': insightReports,
      if (weeklyInsights.isNotEmpty) 'weeklyInsights': weeklyInsights,
    };
    final response = await _authorizedRequest<Map<String, dynamic>>(
      () => _dio.post<Map<String, dynamic>>(
        '/sync/push',
        data: payload,
      ),
    );
    return Map<String, dynamic>.from(response.data ?? const {});
  }

  @override
  Future<Map<String, dynamic>> pushRecords(
    List<Map<String, dynamic>> records,
  ) {
    return pushData(records: records);
  }

  @override
  Future<Map<String, dynamic>> pull({required String cursor}) async {
    final response = await _authorizedRequest<Map<String, dynamic>>(
      () => _dio.get<Map<String, dynamic>>(
        '/sync/pull',
        queryParameters: {'cursor': cursor},
      ),
    );
    return Map<String, dynamic>.from(response.data ?? const {});
  }

  @override
  Future<Map<String, dynamic>> listRecords() async {
    final response = await _authorizedRequest<Map<String, dynamic>>(
      () => _dio.get<Map<String, dynamic>>('/records'),
    );
    return Map<String, dynamic>.from(response.data ?? const {});
  }

  @override
  Future<Map<String, dynamic>> createRecord(
    Map<String, dynamic> record,
  ) async {
    final response = await _authorizedRequest<Map<String, dynamic>>(
      () => _dio.post<Map<String, dynamic>>(
        '/records',
        data: record,
      ),
    );
    return Map<String, dynamic>.from(response.data ?? const {});
  }

  @override
  Future<Map<String, dynamic>> updateRecord(
    String id,
    Map<String, dynamic> record,
  ) async {
    final response = await _authorizedRequest<Map<String, dynamic>>(
      () => _dio.put<Map<String, dynamic>>(
        '/records/$id',
        data: record,
      ),
    );
    return Map<String, dynamic>.from(response.data ?? const {});
  }

  @override
  Future<Map<String, dynamic>> deleteRecord(String id) async {
    final response = await _authorizedRequest<Map<String, dynamic>>(
      () => _dio.delete<Map<String, dynamic>>('/records/$id'),
    );
    return Map<String, dynamic>.from(response.data ?? const {});
  }

  @override
  Future<Map<String, dynamic>> updateProfile(
    Map<String, dynamic> profile,
  ) async {
    final response = await _authorizedRequest<Map<String, dynamic>>(
      () => _dio.put<Map<String, dynamic>>(
        '/me/profile',
        data: profile,
      ),
    );
    return Map<String, dynamic>.from(response.data ?? const {});
  }

  @override
  Future<Map<String, dynamic>> updateDailyMood(
    String date,
    Map<String, dynamic> mood,
  ) async {
    final response = await _authorizedRequest<Map<String, dynamic>>(
      () => _dio.put<Map<String, dynamic>>(
        '/daily/$date/mood',
        data: mood,
      ),
    );
    return Map<String, dynamic>.from(response.data ?? const {});
  }

  @override
  Future<Map<String, dynamic>> updateDailySummary(
    String date,
    Map<String, dynamic> summary,
  ) async {
    final response = await _authorizedRequest<Map<String, dynamic>>(
      () => _dio.put<Map<String, dynamic>>(
        '/daily/$date/summary',
        data: summary,
      ),
    );
    return Map<String, dynamic>.from(response.data ?? const {});
  }

  @override
  Future<Map<String, dynamic>> upsertReport({
    required String periodType,
    required String periodKey,
    required Map<String, dynamic> report,
  }) async {
    final response = await _authorizedRequest<Map<String, dynamic>>(
      () => _dio.put<Map<String, dynamic>>(
        '/reports/$periodType/${Uri.encodeComponent(periodKey)}',
        data: report,
      ),
    );
    return Map<String, dynamic>.from(response.data ?? const {});
  }

  @override
  Future<Map<String, dynamic>> listSarahLetters() async {
    final response = await _authorizedRequest<Map<String, dynamic>>(
      () => _dio.get<Map<String, dynamic>>('/sarah/letters'),
    );
    return Map<String, dynamic>.from(response.data ?? const {});
  }

  @override
  Future<Map<String, dynamic>> ensureSarahWelcomeLetter() async {
    final response = await _authorizedRequest<Map<String, dynamic>>(
      () => _dio.post<Map<String, dynamic>>('/sarah/letters/welcome'),
    );
    return Map<String, dynamic>.from(response.data ?? const {});
  }

  @override
  Future<Map<String, dynamic>> migrateLegacySarahLetters(
    List<Map<String, dynamic>> letters,
  ) async {
    final response = await _authorizedRequest<Map<String, dynamic>>(
      () => _dio.post<Map<String, dynamic>>(
        '/sarah/letters/migrate-legacy',
        data: {'letters': letters},
      ),
    );
    return Map<String, dynamic>.from(response.data ?? const {});
  }

  @override
  Future<Map<String, dynamic>> updateSarahLetter(
    String id,
    Map<String, dynamic> data,
  ) async {
    final response = await _authorizedRequest<Map<String, dynamic>>(
      () => _dio.patch<Map<String, dynamic>>(
        '/sarah/letters/${Uri.encodeComponent(id)}',
        data: data,
      ),
    );
    return Map<String, dynamic>.from(response.data ?? const {});
  }

  @override
  Future<void> deleteSarahLetter(String id) async {
    await _authorizedRequest<dynamic>(
      () => _dio.delete<dynamic>(
        '/sarah/letters/${Uri.encodeComponent(id)}',
      ),
    );
  }

  // ── Device API ────────────────────────────────────────────────────────────

  @override
  Future<void> registerDeviceToken(
    String token, {
    String platform = 'ios',
  }) async {
    await _authorizedRequest<dynamic>(
      () => _dio.post<dynamic>(
        '/devices/token',
        data: {'token': token, 'platform': platform},
      ),
    );
  }

  // ── Analysis API ──────────────────────────────────────────────────────────

  @override
  Future<Map<String, dynamic>> getWeeklyAnalysis({
    required String startDate,
    required String endDate,
  }) async {
    final response = await _authorizedRequest<Map<String, dynamic>>(
      () => _dio.get<Map<String, dynamic>>(
        '/api/v1/analysis/weekly',
        queryParameters: {
          'start_date': startDate,
          'end_date': endDate,
        },
      ),
    );
    return Map<String, dynamic>.from(response.data ?? const {});
  }

  @override
  Future<Map<String, dynamic>> getEmotionTrend({
    required String startDate,
    required String endDate,
    String granularity = 'week',
    int topN = 5,
  }) async {
    final response = await _authorizedRequest<Map<String, dynamic>>(
      () => _dio.get<Map<String, dynamic>>(
        '/api/v1/analysis/emotion-trend',
        queryParameters: {
          'start_date': startDate,
          'end_date': endDate,
          'granularity': granularity,
          'top_n': topN,
        },
      ),
    );
    return Map<String, dynamic>.from(response.data ?? const {});
  }

  // Guest credentials stay in memory and never enter the account token store.
  ({String token, DateTime expires})? _guest;
  Future<String>? _issuingGuest;

  Future<String> _guestToken() {
    final cached = _guest;
    if (cached != null &&
        cached.expires
            .isAfter(DateTime.now().add(const Duration(seconds: 30)))) {
      return Future.value(cached.token);
    }
    return _issuingGuest ??=
        _issueGuest().whenComplete(() => _issuingGuest = null);
  }

  Future<String> _issueGuest() async {
    // The account APIs set a shared Authorization header. Strip it on this
    // request only, including when signing out and immediately using AI.
    final options = Options(method: 'POST', followRedirects: false).compose(
        _dio.options, '/api/v1/ai/guest-token',
        data: const <String, dynamic>{});
    options.headers
        .removeWhere((name, _) => name.toLowerCase() == 'authorization');
    final response = await _dio.fetch<Map<String, dynamic>>(options);
    final token = response.data?['guestToken'];
    final expiry =
        DateTime.tryParse(response.data?['expiresAt']?.toString() ?? '');
    if (token is! String ||
        !token.startsWith('guest_') ||
        expiry == null ||
        !expiry.isAfter(DateTime.now())) {
      throw const OceanAuthException('Invalid guest credentials');
    }
    _guest = (token: token, expires: expiry);
    return token;
  }

  Future<Map<String, dynamic>> postAI(String path, Map<String, dynamic> body,
      Future<bool> Function() authorized) async {
    if (!const {
      // v1：老客户端沿用，契约不变。
      'ai/nvc',
      'ai/daily-summary',
      // v2：Sarah 2.0 新客户端显式调用。
      'ai/nvc-v2',
      'ai/daily-summary-v2',
      'ai/deep-analysis',
      'ai/sarah-comfort',
    }.contains(path)) {
      throw ArgumentError.value(path, 'path');
    }
    final initial = await tokenStore.readTokens();
    final owner = initial?.userId ?? initial?.phone ?? initial?.email;
    Future<OceanAuthTokens?> checkAccess() async {
      if (!await authorized()) throw StateError('ai_authorization_required');
      final current = await tokenStore.readTokens();
      if ((initial == null) != (current == null) ||
          owner != (current?.userId ?? current?.phone ?? current?.email)) {
        throw const OceanAuthException('Account changed during analysis');
      }
      return current;
    }

    Future<Response<Map<String, dynamic>>> send(String token) =>
        _dio.post<Map<String, dynamic>>('/api/v1/$path',
            data: body,
            options: Options(
                followRedirects: false,
                headers: {'Authorization': 'Bearer $token'}));

    Future<Response<Map<String, dynamic>>> guestRequest(
        {bool retry = true}) async {
      await checkAccess();
      final token = await _guestToken();
      await checkAccess();
      try {
        return await send(token);
      } on DioException catch (error) {
        if (error.response?.statusCode != 401) rethrow;
        if (_guest?.token == token) _guest = null;
        if (!retry) rethrow;
        return guestRequest(retry: false);
      }
    }

    try {
      final response = initial == null
          ? await guestRequest()
          : await _authorizedRequest<Map<String, dynamic>>(() async {
              final access = (await checkAccess())?.accessToken;
              if (access == null) {
                throw const OceanAuthException('Missing access token');
              }
              return send(access);
            });
      await checkAccess();
      if (response.data == null) {
        throw const FormatException('Empty AI response');
      }
      return response.data!;
    } on DioException catch (error) {
      throw OceanApiException.fromDio(error);
    }
  }

  Future<Response<T>> _authorizedRequest<T>(
    Future<Response<T>> Function() request, {
    bool hasRetried = false,
  }) async {
    final generation = _sessionGeneration;
    final usedToken = await _applyAccessToken();
    try {
      return await request();
    } on DioException catch (error) {
      if (error.response?.statusCode == 401 && !hasRetried) {
        // 若期间已有别的请求刷新过 token，直接用新 token 重试，跳过刷新，
        // 避免拿已被轮换作废的旧 refreshToken 去刷而误判 session 过期。
        final latest = (await tokenStore.readTokens())?.accessToken;
        if (generation != _sessionGeneration || latest == null) {
          throw const OceanAuthException('Session changed');
        }
        if (latest.isNotEmpty && latest != usedToken) {
          return _authorizedRequest(request, hasRetried: true);
        }
        await refresh();
        if (generation != _sessionGeneration) {
          throw const OceanAuthException('Session changed');
        }
        return _authorizedRequest(request, hasRetried: true);
      }
      throw OceanApiException.fromDio(error);
    }
  }

  /// 应用当前 access token 到请求头，并返回所用 token（供 401 重试比对）。
  Future<String> _applyAccessToken() async {
    final tokens = await tokenStore.readTokens();
    final accessToken = tokens?.accessToken;
    if (accessToken == null || accessToken.isEmpty) {
      throw const OceanAuthException('Missing access token');
    }
    _dio.options.headers['Authorization'] = 'Bearer $accessToken';
    return accessToken;
  }

  Future<OceanAuthTokens> _saveAuthResponse(
    Map<String, dynamic>? data,
    String? email, {
    int? refreshGeneration,
  }) async {
    final accessToken = data?['accessToken'] as String?;
    final refreshToken = data?['refreshToken'] as String?;
    if (accessToken == null || refreshToken == null) {
      throw const OceanAuthException('Invalid auth response');
    }
    final user = data?['user'];
    final userMap = user is Map ? Map<String, dynamic>.from(user) : null;
    final responseUserId = _emptyToNull(userMap?['id']?.toString());
    final responseEmail = _emptyToNull(userMap?['email']?.toString());
    final responsePhone = _emptyToNull(userMap?['phone']?.toString());
    final tokens = OceanAuthTokens(
      accessToken: accessToken,
      refreshToken: refreshToken,
      userId: responseUserId,
      email: responseEmail ?? email,
      phone: responsePhone,
    );
    await _writeSession(() async {
      if (refreshGeneration != null &&
          refreshGeneration != _sessionGeneration) {
        throw const OceanAuthException('Session changed');
      }
      await tokenStore.saveTokens(tokens);
      if (refreshGeneration == null) {
        _sessionGeneration++;
        _refreshInFlight = null;
      }
    });
    return tokens;
  }

  String? _emptyToNull(String? value) {
    final normalized = value?.trim();
    return normalized == null || normalized.isEmpty ? null : normalized;
  }
}

class OceanAuthException implements Exception {
  const OceanAuthException(this.message);

  final String message;

  @override
  String toString() => 'OceanAuthException: $message';
}

class OceanApiException implements Exception {
  const OceanApiException(this.message, {this.statusCode});

  factory OceanApiException.fromDio(DioException error) {
    return OceanApiException(
      _extractMessage(error),
      statusCode: error.response?.statusCode,
    );
  }

  final String message;
  final int? statusCode;

  static String _extractMessage(DioException error) {
    final data = error.response?.data;
    if (data is Map) {
      final rawMessage = data['message'];
      if (rawMessage is List) {
        return rawMessage.map((item) => item.toString()).join('\n');
      }
      if (rawMessage != null) {
        return rawMessage.toString();
      }
      final errorText = data['error'];
      if (errorText != null) return errorText.toString();
    }
    if (data is String && data.trim().isNotEmpty) {
      return data.trim();
    }
    final statusCode = error.response?.statusCode;
    if (statusCode != null) return '请求失败（HTTP $statusCode）';
    return error.message ?? '网络请求失败';
  }

  String get displayMessage => _translateKnownMessage(message);

  static String _translateKnownMessage(String message) {
    if (message.contains('password must be longer than or equal to 8')) {
      return '密码至少需要 8 位';
    }
    if (message.contains('email must be an email')) {
      return '请输入有效的邮箱地址';
    }
    if (message.contains('Email already registered')) {
      return '这个邮箱已经注册，请直接登录';
    }
    if (message.contains('Invalid credentials')) {
      return '邮箱或密码不正确';
    }
    if (message.contains('Invalid refresh token')) {
      return '登录状态已失效，请重新登录';
    }
    if (message.contains('Missing bearer token')) {
      return '请先登录 Ocean 账号';
    }
    if (message.contains('Invalid SMS verification code')) {
      return '验证码错误或已过期';
    }
    if (message.contains('isv.ValidateFail') || message.contains('验证码校验失败')) {
      return '验证码已失效或已被使用，请重新获取验证码';
    }
    if (message.contains('Too Many Requests') ||
        message.contains('验证码发送过于频繁')) {
      return '验证码发送过于频繁，请稍后再试';
    }
    return message;
  }

  @override
  String toString() => displayMessage;
}
