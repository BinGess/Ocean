import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindflow/core/network/ocean_api_client.dart';

void main() {
  test('register converts validation response into readable exception',
      () async {
    final adapter = _FakeAdapter((options) {
      return _jsonResponse(
        statusCode: 400,
        body: {
          'statusCode': 400,
          'message': ['password must be longer than or equal to 8 characters'],
        },
        requestOptions: options,
      );
    });
    final client = OceanApiClient(
      tokenStore: _MemoryTokenStore(),
      dio: Dio(BaseOptions(baseUrl: 'https://api.example.test'))
        ..httpClientAdapter = adapter,
    );

    expect(
      () => client.register(
        email: 'user@example.com',
        password: 'short',
      ),
      throwsA(
        isA<OceanApiException>().having(
          (error) => error.message,
          'message',
          'password must be longer than or equal to 8 characters',
        ),
      ),
    );
  });

  test('pushRecords refreshes expired access token and retries once', () async {
    final adapter = _FakeAdapter((options) {
      if (options.path == '/sync/push' &&
          options.headers['Authorization'] == 'Bearer old-access') {
        return _jsonResponse(
          statusCode: 401,
          body: {'message': 'expired'},
          requestOptions: options,
        );
      }
      if (options.path == '/auth/refresh') {
        return _jsonResponse(
          body: {
            'accessToken': 'new-access',
            'refreshToken': 'new-refresh',
          },
          requestOptions: options,
        );
      }
      if (options.path == '/sync/push' &&
          options.headers['Authorization'] == 'Bearer new-access') {
        return _jsonResponse(
          statusCode: 201,
          body: {'accepted': 1, 'ignored': 0, 'cursor': '7'},
          requestOptions: options,
        );
      }
      return _jsonResponse(
        statusCode: 500,
        body: {'message': 'unexpected request'},
        requestOptions: options,
      );
    });
    final tokenStore = _MemoryTokenStore(
      accessToken: 'old-access',
      refreshToken: 'old-refresh',
    );
    final client = OceanApiClient(
      tokenStore: tokenStore,
      dio: Dio(BaseOptions(baseUrl: 'https://api.example.test'))
        ..httpClientAdapter = adapter,
    );

    final result = await client.pushRecords([
      {'id': 'record-1'},
    ]);

    expect(result['cursor'], '7');
    expect(tokenStore.accessToken, 'new-access');
    expect(tokenStore.refreshToken, 'new-refresh');
  });

  test('login waits until tokens are persisted before returning', () async {
    final adapter = _FakeAdapter((options) {
      return _jsonResponse(
        body: {
          'accessToken': 'access-after-login',
          'refreshToken': 'refresh-after-login',
        },
        requestOptions: options,
      );
    });
    final tokenStore = _DelayedTokenStore();
    final client = OceanApiClient(
      tokenStore: tokenStore,
      dio: Dio(BaseOptions(baseUrl: 'https://api.example.test'))
        ..httpClientAdapter = adapter,
    );

    await client.login(
      email: 'user@example.com',
      password: 'StrongerPass123',
    );

    expect(tokenStore.saveCompleted, isTrue);
    expect((await tokenStore.readTokens())?.accessToken, 'access-after-login');
  });

  test('createRecord posts to server-first records endpoint', () async {
    RequestOptions? captured;
    final adapter = _FakeAdapter((options) {
      captured = options;
      return _jsonResponse(
        statusCode: 201,
        body: {
          'revision': '1',
          'data': {
            'id': 'record-1',
            'type': 'quick_note',
            'transcription': 'server first',
            'createdAt': '2026-05-08T08:00:00.000Z',
            'updatedAt': '2026-05-08T08:01:00.000Z',
            'audioUrl': null,
          },
        },
        requestOptions: options,
      );
    });
    final client = OceanApiClient(
      tokenStore: _MemoryTokenStore(
        accessToken: 'access',
        refreshToken: 'refresh',
      ),
      dio: Dio(BaseOptions(baseUrl: 'https://api.example.test'))
        ..httpClientAdapter = adapter,
    );

    final result = await client.createRecord({
      'id': 'record-1',
      'type': 'quick_note',
      'transcription': 'server first',
      'createdAt': '2026-05-08T08:00:00.000Z',
      'updatedAt': '2026-05-08T08:01:00.000Z',
      'audioUrl': '/private/local/audio.wav',
    });

    expect(result['revision'], '1');
    expect(result['data'], isA<Map<String, dynamic>>());
    expect(captured?.path, '/records');
    expect(captured?.method, 'POST');
    expect(captured?.headers['Authorization'], 'Bearer access');
  });

  test('sends SMS code and logs in through phone endpoint', () async {
    final paths = <String>[];
    final tokenStore = _MemoryTokenStore();
    final adapter = _FakeAdapter((options) {
      paths.add('${options.method} ${options.path}');
      if (options.path == '/auth/sms/login') {
        return _jsonResponse(
          statusCode: 201,
          body: {
            'accessToken': 'sms-access',
            'refreshToken': 'sms-refresh',
            'user': {'phone': '138****8000'},
          },
          requestOptions: options,
        );
      }
      return _jsonResponse(
        statusCode: 201,
        body: {'success': true, 'cooldownSeconds': 60},
        requestOptions: options,
      );
    });
    final client = OceanApiClient(
      tokenStore: tokenStore,
      dio: Dio(BaseOptions(baseUrl: 'https://api.example.test'))
        ..httpClientAdapter = adapter,
    );

    await client.sendSmsCode(phone: '13800138000');
    await client.loginWithSms(phone: '13800138000', code: '123456');

    expect(paths, [
      'POST /auth/sms/send-code',
      'POST /auth/sms/login',
    ]);
    expect(tokenStore.accessToken, 'sms-access');
    expect(tokenStore.refreshToken, 'sms-refresh');
  });

  test('translates Aliyun SMS verification failure into readable text',
      () async {
    const error = OceanApiException(
      '验证码校验失败：isv.ValidateFail: code: 400, 验证失败 request id: 123',
      statusCode: 400,
    );

    expect(error.displayMessage, '验证码已失效或已被使用，请重新获取验证码');
  });

  test('updates profile, daily mood, daily summary, and report endpoints',
      () async {
    final paths = <String>[];
    final adapter = _FakeAdapter((options) {
      paths.add('${options.method} ${options.path}');
      return _jsonResponse(
        body: {
          'revision': paths.length.toString(),
          'data': options.data is Map
              ? Map<String, dynamic>.from(options.data as Map)
              : {},
        },
        requestOptions: options,
      );
    });
    final client = OceanApiClient(
      tokenStore: _MemoryTokenStore(
        accessToken: 'access',
        refreshToken: 'refresh',
      ),
      dio: Dio(BaseOptions(baseUrl: 'https://api.example.test'))
        ..httpClientAdapter = adapter,
    );

    await client.updateProfile({'nickname': 'Ocean'});
    await client.updateDailyMood('2026-05-08', {'imagePath': 'calm.png'});
    await client.updateDailySummary('2026-05-08', {'moodWord': '平静'});
    await client.upsertReport(
      periodType: 'weekly',
      periodKey: '2026-05-04 ~ 2026-05-10',
      report: {
        'report': {'id': 'report-1'}
      },
    );

    expect(paths, [
      'PUT /me/profile',
      'PUT /daily/2026-05-08/mood',
      'PUT /daily/2026-05-08/summary',
      'PUT /reports/weekly/2026-05-04%20~%202026-05-10',
    ]);
  });

  test('concurrent 401s trigger only one refresh (single-flight)', () async {
    var refreshCalls = 0;
    final adapter = _FakeAdapter((options) {
      if (options.path == '/auth/refresh') {
        refreshCalls += 1;
        // 刷新故意延迟，确保两个并发请求都进入「等待刷新」窗口，
        // 从而验证单飞：二者复用同一次刷新，而不是各刷各的。
        return Future<ResponseBody>.delayed(
          const Duration(milliseconds: 50),
          () => _jsonResponse(
            body: {
              'accessToken': 'new-access',
              'refreshToken': 'new-refresh',
            },
            requestOptions: options,
          ),
        );
      }
      if (options.path == '/sync/push' &&
          options.headers['Authorization'] == 'Bearer old-access') {
        return _jsonResponse(
          statusCode: 401,
          body: {'message': 'expired'},
          requestOptions: options,
        );
      }
      if (options.path == '/sync/push' &&
          options.headers['Authorization'] == 'Bearer new-access') {
        return _jsonResponse(
          statusCode: 201,
          body: {'accepted': 1, 'ignored': 0, 'cursor': '7'},
          requestOptions: options,
        );
      }
      return _jsonResponse(
        statusCode: 500,
        body: {'message': 'unexpected request'},
        requestOptions: options,
      );
    });
    final tokenStore = _MemoryTokenStore(
      accessToken: 'old-access',
      refreshToken: 'old-refresh',
    );
    final client = OceanApiClient(
      tokenStore: tokenStore,
      dio: Dio(BaseOptions(baseUrl: 'https://api.example.test'))
        ..httpClientAdapter = adapter,
    );

    final results = await Future.wait([
      client.pushRecords([
        {'id': 'record-1'},
      ]),
      client.pushRecords([
        {'id': 'record-2'},
      ]),
    ]);

    expect(refreshCalls, 1);
    expect(results.every((r) => r['cursor'] == '7'), isTrue);
    expect(tokenStore.accessToken, 'new-access');
    expect(tokenStore.refreshToken, 'new-refresh');
  });
  for (final status in [200, 401, 503]) {
    test('late refresh ($status) cannot replace or expire a new login',
        () async {
      final store =
          _MemoryTokenStore(accessToken: 'old', refreshToken: 'old-refresh');
      final started = Completer<void>();
      final release = Completer<void>();
      var expirations = 0;
      final adapter = _FakeAdapter((opts) async {
        if (opts.path == '/auth/refresh') {
          started.complete();
          await release.future;
          return _jsonResponse(
              requestOptions: opts,
              statusCode: status,
              body: {'accessToken': 'late', 'refreshToken': 'late-refresh'});
        }
        if (opts.path == '/auth/sms/login') {
          return _jsonResponse(
              requestOptions: opts,
              body: {'accessToken': 'new', 'refreshToken': 'new-refresh'});
        }
        return _jsonResponse(requestOptions: opts, statusCode: 401, body: {});
      });
      final api = OceanApiClient(
          tokenStore: store,
          onSessionExpired: () => expirations++,
          dio: Dio(BaseOptions(baseUrl: 'https://api.example.test'))
            ..httpClientAdapter = adapter);
      final stale = expectLater(api.getSnapshot(),
          throwsA(anyOf(isA<OceanAuthException>(), isA<OceanApiException>())));
      await started.future;
      await api.loginWithSms(phone: '13800138000', code: '123456');
      release.complete();
      await stale;
      expect(store.accessToken, 'new');
      expect(expirations, 0);
    });
  }
  for (final status in [401, 503]) {
    test(
        'refresh $status distinguishes rejected credentials from a temporary failure',
        () async {
      final store =
          _MemoryTokenStore(accessToken: 'old', refreshToken: 'refresh');
      var expirations = 0;
      final adapter = _FakeAdapter((opts) => _jsonResponse(
          requestOptions: opts,
          statusCode: opts.path == '/auth/refresh' ? status : 401,
          body: {}));
      final api = OceanApiClient(
          tokenStore: store,
          onSessionExpired: () => expirations++,
          dio: Dio(BaseOptions(baseUrl: 'https://api.example.test'))
            ..httpClientAdapter = adapter);
      await expectLater(api.getSnapshot(), throwsA(isA<OceanApiException>()));
      expect(await api.isSignedIn, status != 401);
      expect(expirations, status == 401 ? 1 : 0);
    });
  }

  group('AI identity', () {
    late _MemoryTokenStore store;
    late OceanApiClient api;
    final paths = <String>[];
    final headers = <String?>[];
    int signings = 0;
    int failures = 0;
    int status = 401;
    bool granted = true;
    bool expired = false;
    Future<Map<String, dynamic>> analyze() =>
        api.postAI('ai/nvc', {'transcription': 'test'}, () async => granted);
    setUp(() {
      paths.clear();
      headers.clear();
      signings = 0;
      failures = 0;
      status = 401;
      granted = true;
      expired = false;
      store = _MemoryTokenStore();
      final dio = Dio(BaseOptions(
          baseUrl: 'https://api.example.test',
          headers: {'Authorization': 'Bearer stale'}));
      dio.httpClientAdapter = _FakeAdapter((options) async {
        paths.add(options.path);
        headers.add(options.headers['Authorization'] as String?);
        ResponseBody response(Map<String, dynamic> body, [int code = 200]) =>
            _jsonResponse(
                body: body, statusCode: code, requestOptions: options);
        if (options.path == '/api/v1/ai/guest-token') {
          signings++;
          await Future<void>.delayed(const Duration(milliseconds: 5));
          return response({
            'guestToken': 'guest_$signings',
            'expiresAt': DateTime.now()
                .toUtc()
                .add(Duration(minutes: expired ? -1 : 15))
                .toIso8601String()
          });
        }
        if (options.path == '/auth/refresh') {
          return response({'accessToken': 'new', 'refreshToken': 'next'});
        }
        if (failures > 0) {
          failures--;
          return response({'message': 'failed'}, status);
        }
        return response({'ok': true});
      });
      api = OceanApiClient(tokenStore: store, dio: dio);
    });

    test('shares issuance, never leaks account headers or persists guest login',
        () async {
      await Future.wait([analyze(), analyze()]);
      await analyze();
      expect(signings, 1);
      expect(headers,
          [null, 'Bearer guest_1', 'Bearer guest_1', 'Bearer guest_1']);
      expect(await api.isSignedIn, isFalse);
    });
    test('renews guest once on 401 and never refreshes an account', () async {
      failures = 2;
      await expectLater(analyze(), throwsA(isA<OceanApiException>()));
      expect(signings, 2);
      expect(headers, [null, 'Bearer guest_1', null, 'Bearer guest_2']);
    });
    test('does not renew on rate limits', () async {
      failures = 1;
      status = 429;
      await expectLater(analyze(), throwsA(isA<OceanApiException>()));
      expect(paths.length, 2);
    });
    test('refuses an expired credential before transmitting text', () async {
      expired = true;
      await expectLater(analyze(), throwsA(isA<OceanAuthException>()));
      expect(paths, ['/api/v1/ai/guest-token']);
    });
    test(
        'uses login refresh after guest and a scoped guest header after logout',
        () async {
      await analyze();
      store.accessToken = 'account';
      store.refreshToken = 'refresh';
      failures = 1;
      await analyze();
      expect(headers.last, 'Bearer new');
      expect(paths.where((p) => p == '/auth/refresh'), hasLength(1));
      await store.clear();
      await analyze();
      expect(headers.last, 'Bearer guest_1');
    });
    test('does not fall back to guest on a rejected login token', () async {
      store.accessToken = 'account';
      store.refreshToken = 'refresh';
      failures = 2;
      await expectLater(analyze(), throwsA(isA<OceanApiException>()));
      expect(signings, 0);
    });
    test('requires consent and limits guest calls to analysis routes',
        () async {
      granted = false;
      await expectLater(analyze(), throwsStateError);
      await expectLater(api.postAI('sync/snapshot', {}, () async => true),
          throwsArgumentError);
      expect(paths, isEmpty);
    });
    test('stops if user signs in while waiting for guest issuance', () async {
      final pending = analyze();
      while (paths.isEmpty) {
        await Future<void>.delayed(Duration.zero);
      }
      store.accessToken = 'account';
      store.refreshToken = 'refresh';
      await expectLater(pending, throwsA(isA<OceanAuthException>()));
      expect(paths, ['/api/v1/ai/guest-token']);
    });
  });
}

typedef _Responder = FutureOr<ResponseBody> Function(RequestOptions options);

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this._responder);

  final _Responder _responder;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return _responder(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse({
  int statusCode = 200,
  required Map<String, dynamic> body,
  required RequestOptions requestOptions,
}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

class _MemoryTokenStore implements OceanTokenStore {
  _MemoryTokenStore({this.accessToken, this.refreshToken});

  String? accessToken;

  String? refreshToken;

  String? userId;
  String? email;
  String? phone;

  @override
  Future<OceanAuthTokens?> readTokens() async {
    final access = accessToken;
    final refresh = refreshToken;
    if (access == null || refresh == null) return null;
    return OceanAuthTokens(
      accessToken: access,
      refreshToken: refresh,
      userId: userId,
      email: email,
      phone: phone,
    );
  }

  @override
  Future<void> saveTokens(OceanAuthTokens tokens) async {
    accessToken = tokens.accessToken;
    refreshToken = tokens.refreshToken;
    userId = tokens.userId;
    email = tokens.email;
    phone = tokens.phone;
  }

  @override
  Future<void> clear() async {
    accessToken = null;
    refreshToken = null;
    userId = null;
    email = null;
    phone = null;
  }
}

class _DelayedTokenStore extends _MemoryTokenStore {
  bool saveCompleted = false;

  @override
  Future<void> saveTokens(OceanAuthTokens tokens) async {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await super.saveTokens(tokens);
    saveCompleted = true;
  }
}
