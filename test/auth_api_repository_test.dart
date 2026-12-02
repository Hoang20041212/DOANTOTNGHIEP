import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:social_commerce_app/core/api/api_client.dart';
import 'package:social_commerce_app/core/api/api_exception.dart';
import 'package:social_commerce_app/core/api/token_storage.dart';
import 'package:social_commerce_app/core/repositories/repository_models.dart';
import 'package:social_commerce_app/data/auth_controller.dart';
import 'package:social_commerce_app/repositories/api/auth_repository_impl.dart';

import 'helpers/fake_http_adapter.dart';

void main() {
  const user = {
    'id': '01ARZ3NDEKTSV4RRFFQ69G5FAV',
    'username': 'demo',
    'email': 'demo@lume.vn',
    'display_name': 'Lume Demo',
    'avatar_url': null,
  };

  test('login stores tokens and maps authenticated user', () async {
    final storage = MemoryTokenStorage();
    final adapter = FakeHttpAdapter((options) {
      expect(options.path, endsWith('/auth/login'));
      expect((options.data as Map)['login'], 'demo@lume.vn');
      expect(options.headers['Authorization'], isNull);
      return const FakeHttpResponse(200, {
        'success': true,
        'data': {
          'user': user,
          'access_token': 'access',
          'refresh_token': 'refresh',
          'expires_in': 900,
        },
      });
    });
    final repository = AuthRepositoryImpl(
      client: ApiClient(
        tokenStorage: storage,
        dio: Dio()..httpClientAdapter = adapter,
        baseUrl: 'https://lume.test/api/v1',
      ),
      storage: storage,
    );

    final result = await repository.login(
      const LoginInput(identifier: 'demo@lume.vn', password: 'Lume123!'),
    );
    expect(result.username, 'demo');
    expect(result.avatarUrl, isEmpty);
    expect(await storage.readAccessToken(), 'access');
    expect(await storage.readRefreshToken(), 'refresh');
  });

  test('register sends confirmation and stores returned session', () async {
    final storage = MemoryTokenStorage();
    final adapter = FakeHttpAdapter((options) {
      final body = options.data as Map;
      expect(body['password_confirmation'], body['password']);
      return const FakeHttpResponse(201, {
        'success': true,
        'data': {
          'user': user,
          'access_token': 'registered-access',
          'refresh_token': 'registered-refresh',
        },
      });
    });
    final repository = AuthRepositoryImpl(
      client: ApiClient(
        tokenStorage: storage,
        dio: Dio()..httpClientAdapter = adapter,
        baseUrl: 'https://lume.test/api/v1',
      ),
      storage: storage,
    );
    await repository.register(
      const RegisterInput(
        displayName: 'Demo',
        username: 'demo',
        email: 'demo@lume.vn',
        password: 'Lume123!',
      ),
    );
    expect(await storage.readAccessToken(), 'registered-access');
  });

  test('session restore loads me and logout clears local tokens', () async {
    final storage = MemoryTokenStorage(
      accessToken: 'access',
      refreshToken: 'refresh',
    );
    final adapter = FakeHttpAdapter((options) {
      if (options.path.endsWith('/auth/me')) {
        expect(options.headers['Authorization'], 'Bearer access');
        return const FakeHttpResponse(200, {'success': true, 'data': user});
      }
      return const FakeHttpResponse(204);
    });
    final repository = AuthRepositoryImpl(
      client: ApiClient(
        tokenStorage: storage,
        dio: Dio()..httpClientAdapter = adapter,
        baseUrl: 'https://lume.test/api/v1',
      ),
      storage: storage,
    );
    final controller = AuthController(repository: repository);
    addTearDown(controller.dispose);
    await controller.restoreSession();
    expect(controller.isAuthenticated, isTrue);
    expect(controller.currentUser?.id, user['id']);
    await repository.logout();
    expect(await storage.readAccessToken(), isNull);
  });

  test('session restore cannot leave the app loading forever', () async {
    final storage = _HangingTokenStorage();
    final repository = AuthRepositoryImpl(
      client: ApiClient(
        tokenStorage: storage,
        baseUrl: 'https://lume.test/api/v1',
      ),
      storage: storage,
    );
    final controller = AuthController(
      repository: repository,
      sessionRestoreTimeout: const Duration(milliseconds: 20),
    );
    addTearDown(controller.dispose);

    await controller.restoreSession();

    expect(controller.isRestoring, isFalse);
    expect(controller.isAuthenticated, isFalse);
  });

  test('backend login error is exposed as structured ApiException', () async {
    final storage = MemoryTokenStorage();
    final repository = AuthRepositoryImpl(
      client: ApiClient(
        tokenStorage: storage,
        dio: Dio()
          ..httpClientAdapter = FakeHttpAdapter(
            (_) => const FakeHttpResponse(401, {
              'success': false,
              'message': 'Thông tin đăng nhập không chính xác',
              'code': 'UNAUTHENTICATED',
              'errors': {},
            }),
          ),
        baseUrl: 'https://lume.test/api/v1',
      ),
      storage: storage,
    );
    await expectLater(
      repository.login(const LoginInput(identifier: 'demo', password: 'wrong')),
      throwsA(
        isA<ApiException>().having(
          (error) => error.error.code,
          'code',
          'UNAUTHENTICATED',
        ),
      ),
    );
  });
}

class _HangingTokenStorage implements TokenStorage {
  final Completer<String?> _readCompleter = Completer<String?>();

  @override
  Future<String?> readAccessToken() => _readCompleter.future;

  @override
  Future<String?> readRefreshToken() => _readCompleter.future;

  @override
  Future<void> writeTokens(TokenPair tokens) async {}

  @override
  Future<void> clear() async {}
}
