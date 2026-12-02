import '../../core/api/api_error.dart';
import '../../core/api/api_exception.dart';
import '../../core/repositories/auth_repository.dart';
import '../../core/repositories/repository_models.dart';
import '../../data/auth_mock_data.dart';
import '../../models/auth_user.dart';

class MockAuthRepository implements AuthRepository {
  MockAuthRepository({bool authenticated = false})
    : _credentials = List.of(AuthMockData.credentials),
      _currentUser = authenticated ? AuthMockData.credentials.first.user : null;

  final List<MockCredential> _credentials;
  AuthUser? _currentUser;

  @override
  Future<AuthUser> login(LoginInput input) async {
    await _delay();
    final raw = input.identifier.trim().toLowerCase();
    final normalized = raw.startsWith('@') ? raw.substring(1) : raw;
    final matches = _credentials.where(
      (item) =>
          item.user.email.toLowerCase() == normalized ||
          item.user.username.toLowerCase() == normalized,
    );
    final credential = matches.isEmpty ? null : matches.first;
    if (credential == null || credential.password != input.password) {
      throw const ApiException(
        statusCode: 401,
        error: ApiError(
          message: 'Email hoặc mật khẩu không chính xác',
          code: 'UNAUTHENTICATED',
        ),
      );
    }
    return _currentUser = credential.user;
  }

  @override
  Future<AuthUser> register(RegisterInput input) async {
    await _delay();
    final email = input.email.trim().toLowerCase();
    final username = input.username.trim().toLowerCase();
    if (_credentials.any((item) => item.user.email.toLowerCase() == email)) {
      throw const ApiException(
        statusCode: 422,
        error: ApiError(
          message: 'Email đã được sử dụng',
          code: 'VALIDATION_ERROR',
          errors: {
            'email': ['Email đã được sử dụng'],
          },
        ),
      );
    }
    if (_credentials.any(
      (item) => item.user.username.toLowerCase() == username,
    )) {
      throw const ApiException(
        statusCode: 422,
        error: ApiError(
          message: 'Username đã tồn tại',
          code: 'VALIDATION_ERROR',
          errors: {
            'username': ['Username đã tồn tại'],
          },
        ),
      );
    }
    final user = AuthUser(
      id: 'local_${_credentials.length + 1}',
      displayName: input.displayName.trim(),
      username: username,
      email: email,
      avatarUrl: 'https://i.pravatar.cc/240?u=$username',
    );
    _credentials.add(MockCredential(user: user, password: input.password));
    return _currentUser = user;
  }

  @override
  Future<void> logout() async => _currentUser = null;
  @override
  Future<AuthUser?> getCurrentUser() async => _currentUser;
  @override
  Future<void> refreshSession() async {}
  @override
  Future<String?> forgotPassword(String email) async {
    await _delay();
    return 'mock-reset-token';
  }

  @override
  Future<void> resetPassword({
    required String email,
    required String token,
    required String password,
  }) async {
    await _delay();
    final index = _credentials.indexWhere(
      (item) => item.user.email.toLowerCase() == email.trim().toLowerCase(),
    );
    if (index >= 0) {
      _credentials[index] = MockCredential(
        user: _credentials[index].user,
        password: password,
      );
    }
  }

  Future<void> _delay() =>
      Future<void>.delayed(const Duration(milliseconds: 400));
}
