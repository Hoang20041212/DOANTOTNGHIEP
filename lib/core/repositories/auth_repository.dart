import '../../models/auth_user.dart';
import 'repository_models.dart';

abstract interface class AuthRepository {
  Future<AuthUser> login(LoginInput input);
  Future<AuthUser> register(RegisterInput input);
  Future<void> logout();
  Future<AuthUser?> getCurrentUser();
  Future<void> refreshSession();
  Future<String?> forgotPassword(String email);
  Future<void> resetPassword({
    required String email,
    required String token,
    required String password,
  });
}
