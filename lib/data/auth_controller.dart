import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/api/api_exception.dart';
import '../repositories/api/security_repository.dart';
import '../core/repositories/auth_repository.dart';
import '../core/repositories/repository_models.dart';
import '../models/auth_user.dart';
import '../repositories/mock/mock_auth_repository.dart';
import 'auth_mock_data.dart';

class AuthController extends ChangeNotifier {
  AuthController({
    AuthRepository? repository,
    this.securityRepository,
    bool startAuthenticated = false,
    Duration sessionRestoreTimeout = const Duration(seconds: 8),
  }) : _sessionRestoreTimeout = sessionRestoreTimeout,
       _repository =
           repository ?? MockAuthRepository(authenticated: startAuthenticated),
       _currentUser = startAuthenticated && repository == null
           ? AuthMockData.credentials.first.user
           : null,
       _isRestoring = repository != null;

  final AuthRepository _repository;
  final SecurityRepository? securityRepository;
  final Duration _sessionRestoreTimeout;
  AuthUser? _currentUser;
  bool _isLoading = false;
  bool _isRestoring;
  bool _restoreStarted = false;
  String? _errorMessage;
  String? _resetToken;

  AuthUser? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;
  bool get isLoading => _isLoading;
  bool get isRestoring => _isRestoring;
  String? get errorMessage => _errorMessage;

  Future<void> restoreSession() async {
    if (_restoreStarted) return;
    _restoreStarted = true;
    try {
      _currentUser = await _repository.getCurrentUser().timeout(
        _sessionRestoreTimeout,
      );
    } catch (_) {
      _currentUser = null;
    } finally {
      _isRestoring = false;
      notifyListeners();
    }
  }

  Future<bool> login({required String identifier, required String password}) =>
      _run(() async {
        _currentUser = await _repository.login(
          LoginInput(identifier: identifier, password: password),
        );
      });

  Future<bool> register({
    required String displayName,
    required String username,
    required String email,
    required String password,
  }) => _run(() async {
    _currentUser = await _repository.register(
      RegisterInput(
        displayName: displayName,
        username: username,
        email: email,
        password: password,
      ),
    );
  });

  Future<bool> forgotPassword(String email) => _run(() async {
    _resetToken = await _repository.forgotPassword(email);
  });

  Future<bool> resetPassword({
    required String email,
    required String newPassword,
    String? resetToken,
  }) => _run(() async {
    final token = resetToken?.trim().isNotEmpty == true ? resetToken! : (_resetToken ?? '');
    await _repository.resetPassword(
      email: email,
      token: token,
      password: newPassword,
    );
    _resetToken = null;
  });

  Future<bool> logout() => _run(() async {
    await _repository.logout();
    _currentUser = null;
  });

  void accountClosed() {
    _currentUser = null;
    notifyListeners();
  }

  Future<bool> completeOAuth(String ticket) => _run(() async {
    final user = await securityRepository!.completeOAuth(ticket);
    if (user == null) throw StateError('OAuth pending');
    _currentUser = user;
  });

  Future<bool> reactivate(String login, String password) => _run(() async {
    _currentUser = await securityRepository!.reactivate(login, password);
  });

  void expireSession() {
    if (_currentUser == null) return;
    _currentUser = null;
    _errorMessage = 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.';
    notifyListeners();
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    notifyListeners();
  }

  Future<bool> _run(Future<void> Function() action) async {
    if (_isLoading) return false;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await action();
      return true;
    } on ApiException catch (error) {
      _errorMessage = _friendlyMessage(error);
      return false;
    } catch (_) {
      _errorMessage = 'Không thể kết nối máy chủ. Vui lòng thử lại.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  String _friendlyMessage(ApiException exception) {
    return exception.error.displayMessage;
  }
}
