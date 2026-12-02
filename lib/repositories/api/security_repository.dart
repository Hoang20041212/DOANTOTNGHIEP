import '../../core/api/api_client.dart';
import '../../core/api/token_storage.dart';
import '../../models/auth_user.dart';

class SecurityRepository {
  SecurityRepository(this.client);
  final ApiClient client;

  Map<String, dynamic> _map(Object? json) => Map<String, dynamic>.from(json as Map);
  Future<Map<String, dynamic>> load() async =>
      (await client.get('/auth/security', decoder: _map)).data;
  Future<void> revoke(String id) => client.delete('/auth/sessions/$id');
  Future<void> revokeOthers() => client.postNoContent('/auth/logout-others');
  Future<void> changePassword(String current, String password, bool revoke) =>
      client.postNoContentWithOptions('/auth/password', data: {
        'current_password': current,
        'password': password,
        'password_confirmation': password,
        'revoke_others': revoke,
      });
  Future<void> sendVerification() => client.postNoContent('/auth/email/send');
  Future<void> verify(String token) => client.postNoContentWithOptions(
    '/auth/email/verify', data: {'token': token},
  );
  Future<void> close(String password, String action, String confirmation) async {
    await client.postNoContentWithOptions('/auth/account/close', data: {
      'password': password, 'action': action, 'confirmation': confirmation,
    });
    await client.tokenStorage.clear();
  }
  Future<Map<String, dynamic>> startOAuth(String provider) async =>
      (await client.post('/auth/oauth/$provider/start', authenticated: false, decoder: _map)).data;
  Future<AuthUser?> completeOAuth(String ticket) async {
    final data = (await client.post('/auth/oauth/complete', authenticated: false,
      data: {'ticket': ticket}, decoder: _map)).data;
    if (data['pending'] == true) return null;
    return _save(data);
  }
  Future<AuthUser> reactivate(String login, String password) async => _save(
    (await client.post('/auth/reactivate', authenticated: false,
      data: {'login': login, 'password': password}, decoder: _map)).data,
  );
  Future<AuthUser> _save(Map<String, dynamic> data) async {
    await client.tokenStorage.writeTokens(TokenPair(
      accessToken: data['access_token'] as String,
      refreshToken: data['refresh_token'] as String,
    ));
    return AuthUser.fromJson(_map(data['user']));
  }
}
