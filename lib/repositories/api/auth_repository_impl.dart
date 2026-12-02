import '../../core/api/api_client.dart';
import '../../core/api/token_storage.dart';
import '../../core/repositories/auth_repository.dart';
import '../../core/repositories/repository_models.dart';
import '../../models/auth_user.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl({required ApiClient client, required TokenStorage storage})
    : _client = client,
      _storage = storage;

  final ApiClient _client;
  final TokenStorage _storage;

  @override
  Future<AuthUser> login(LoginInput input) async {
    final response = await _client.post<Map<String, dynamic>>(
      '/auth/login',
      authenticated: false,
      data: {'login': input.identifier.trim(), 'password': input.password},
      decoder: _map,
    );
    return _saveSession(response.data);
  }

  @override
  Future<AuthUser> register(RegisterInput input) async {
    final response = await _client.post<Map<String, dynamic>>(
      '/auth/register',
      authenticated: false,
      data: {
        'display_name': input.displayName.trim(),
        'username': input.username.trim(),
        'email': input.email.trim(),
        'password': input.password,
        'password_confirmation': input.password,
      },
      decoder: _map,
    );
    return _saveSession(response.data);
  }

  Future<AuthUser> _saveSession(Map<String, dynamic> data) async {
    await _storage.writeTokens(
      TokenPair(
        accessToken: data['access_token'].toString(),
        refreshToken: data['refresh_token'].toString(),
      ),
    );
    return AuthUser.fromJson(_map(data['user']));
  }

  @override
  Future<void> logout() async {
    await _client.postNoContent('/auth/logout');
    await _storage.clear();
  }

  @override
  Future<AuthUser?> getCurrentUser() async {
    final tokens = await Future.wait<String?>([
      _storage.readAccessToken(),
      _storage.readRefreshToken(),
    ]);
    final access = tokens[0];
    final refresh = tokens[1];
    if ((access == null || access.isEmpty) &&
        (refresh == null || refresh.isEmpty)) {
      return null;
    }
    final response = await _client.get<AuthUser>(
      '/auth/me',
      decoder: (json) => AuthUser.fromJson(_map(json)),
    );
    return response.data;
  }

  @override
  Future<void> refreshSession() async {
    if (!await _client.refreshSession()) {
      throw StateError('Refresh token không hợp lệ');
    }
  }

  @override
  Future<String?> forgotPassword(String email) async {
    final response = await _client.post<Object?>(
      '/auth/forgot-password',
      authenticated: false,
      data: {'email': email.trim()},
      decoder: (json) => json,
    );
    if (response.data is! Map) return null;
    return (response.data as Map)['reset_token']?.toString();
  }

  @override
  Future<void> resetPassword({
    required String email,
    required String token,
    required String password,
  }) => _client.postNoContentWithOptions(
    '/auth/reset-password',
    authenticated: false,
    data: {
      'email': email,
      'token': token,
      'password': password,
      'password_confirmation': password,
    },
  );

  Map<String, dynamic> _map(Object? value) =>
      Map<String, dynamic>.from(value as Map);
}
