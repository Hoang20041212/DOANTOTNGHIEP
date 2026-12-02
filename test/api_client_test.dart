import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:social_commerce_app/core/api/api_client.dart';
import 'package:social_commerce_app/core/api/api_exception.dart';
import 'package:social_commerce_app/core/api/token_storage.dart';

import 'helpers/fake_http_adapter.dart';

void main() {
  test('parses success envelope and API error', () async {
    final dio = Dio()
      ..httpClientAdapter = FakeHttpAdapter((options) {
        if (options.path.endsWith('/error')) {
          return const FakeHttpResponse(422, {
            'success': false,
            'message': 'Email đã tồn tại',
            'code': 'VALIDATION_ERROR',
            'errors': {
              'email': ['Email đã tồn tại'],
            },
          });
        }
        return const FakeHttpResponse(200, {
          'success': true,
          'data': {'value': 7},
          'message': null,
        });
      });
    final client = ApiClient(
      tokenStorage: MemoryTokenStorage(),
      dio: dio,
      baseUrl: 'https://lume.test/api/v1',
    );

    final success = await client.get<int>(
      '/success',
      authenticated: false,
      decoder: (json) => (json as Map)['value'] as int,
    );
    expect(success.data, 7);

    await expectLater(
      client.get<Object?>(
        '/error',
        authenticated: false,
        decoder: (json) => json,
      ),
      throwsA(
        isA<ApiException>()
            .having((error) => error.error.code, 'code', 'VALIDATION_ERROR')
            .having(
              (error) => error.error.errors['email']?.first,
              'field error',
              'Email đã tồn tại',
            ),
      ),
    );
  });

  test('expired access refreshes, stores rotation and retries once', () async {
    final storage = MemoryTokenStorage(
      accessToken: 'expired-access',
      refreshToken: 'refresh-1',
    );
    var protectedCalls = 0;
    var refreshCalls = 0;
    final mainAdapter = FakeHttpAdapter((options) {
      protectedCalls++;
      if (options.headers['Authorization'] == 'Bearer expired-access') {
        return const FakeHttpResponse(401, {
          'success': false,
          'message': 'Hết hạn',
          'code': 'UNAUTHENTICATED',
          'errors': {},
        });
      }
      return const FakeHttpResponse(200, {
        'success': true,
        'data': {'ok': true},
      });
    });
    final refreshAdapter = FakeHttpAdapter((options) {
      refreshCalls++;
      return const FakeHttpResponse(200, {
        'success': true,
        'data': {
          'access_token': 'access-2',
          'refresh_token': 'refresh-2',
          'expires_in': 900,
        },
      });
    });
    final client = ApiClient(
      tokenStorage: storage,
      dio: Dio()..httpClientAdapter = mainAdapter,
      refreshDio: Dio()..httpClientAdapter = refreshAdapter,
      baseUrl: 'https://lume.test/api/v1',
    );

    final response = await client.get<bool>(
      '/protected',
      decoder: (json) => (json as Map)['ok'] as bool,
    );
    expect(response.data, isTrue);
    expect(protectedCalls, 2);
    expect(refreshCalls, 1);
    expect(await storage.readAccessToken(), 'access-2');
    expect(await storage.readRefreshToken(), 'refresh-2');
  });

  test('concurrent 401 responses share one refresh request', () async {
    final storage = MemoryTokenStorage(
      accessToken: 'expired',
      refreshToken: 'refresh',
    );
    var refreshCalls = 0;
    final mainAdapter = FakeHttpAdapter((options) {
      if (options.headers['Authorization'] == 'Bearer expired') {
        return const FakeHttpResponse(401, {
          'success': false,
          'message': 'Hết hạn',
          'code': 'UNAUTHENTICATED',
          'errors': {},
        });
      }
      return const FakeHttpResponse(200, {'success': true, 'data': true});
    });
    final refreshAdapter = FakeHttpAdapter((options) async {
      refreshCalls++;
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return const FakeHttpResponse(200, {
        'success': true,
        'data': {'access_token': 'new', 'refresh_token': 'new-refresh'},
      });
    });
    final client = ApiClient(
      tokenStorage: storage,
      dio: Dio()..httpClientAdapter = mainAdapter,
      refreshDio: Dio()..httpClientAdapter = refreshAdapter,
      baseUrl: 'https://lume.test/api/v1',
    );

    await Future.wait([
      client.get<bool>('/one', decoder: (json) => json as bool),
      client.get<bool>('/two', decoder: (json) => json as bool),
    ]);
    expect(refreshCalls, 1);
  });

  test(
    'refresh failure clears tokens, logs out and does not retry loop',
    () async {
      final storage = MemoryTokenStorage(
        accessToken: 'expired',
        refreshToken: 'invalid',
      );
      var expiredCallbacks = 0;
      final mainAdapter = FakeHttpAdapter(
        (options) => const FakeHttpResponse(401, {
          'success': false,
          'message': 'Hết hạn',
          'code': 'UNAUTHENTICATED',
          'errors': {},
        }),
      );
      final refreshAdapter = FakeHttpAdapter(
        (options) => const FakeHttpResponse(401, {
          'success': false,
          'message': 'Refresh không hợp lệ',
          'code': 'UNAUTHENTICATED',
          'errors': {},
        }),
      );
      final client = ApiClient(
        tokenStorage: storage,
        dio: Dio()..httpClientAdapter = mainAdapter,
        refreshDio: Dio()..httpClientAdapter = refreshAdapter,
        onSessionExpired: () => expiredCallbacks++,
        baseUrl: 'https://lume.test/api/v1',
      );

      await expectLater(
        client.get<Object?>('/protected', decoder: (json) => json),
        throwsA(isA<ApiException>()),
      );
      expect(await storage.readAccessToken(), isNull);
      expect(await storage.readRefreshToken(), isNull);
      expect(expiredCallbacks, 1);
      expect(mainAdapter.requests, hasLength(1));
      expect(refreshAdapter.requests, hasLength(1));
    },
  );

  test('memory token storage persists and clears a token pair', () async {
    final storage = MemoryTokenStorage();
    await storage.writeTokens(
      const TokenPair(accessToken: 'access', refreshToken: 'refresh'),
    );
    expect(await storage.readAccessToken(), 'access');
    expect(await storage.readRefreshToken(), 'refresh');
    await storage.clear();
    expect(await storage.readAccessToken(), isNull);
    expect(await storage.readRefreshToken(), isNull);
  });
}
