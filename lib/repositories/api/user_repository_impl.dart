import '../../core/api/api_client.dart';
import '../../core/api/pagination_meta.dart';
import '../../core/repositories/repository_models.dart';
import '../../core/repositories/user_repository.dart';
import '../../models/user.dart';

class UserRepositoryImpl implements UserRepository {
  UserRepositoryImpl(this._client);
  final ApiClient _client;

  @override
  Future<User> getUser(String id) async => (await _client.get<User>(
    '/users/$id',
    decoder: (json) => User.fromJson(_map(json)),
  )).data;

  @override
  Future<User> updateCurrentUser(UserProfileUpdate update) async {
    final data = <String, dynamic>{
      if (update.displayName != null) 'display_name': update.displayName,
      if (update.username != null) 'username': _username(update.username!),
      if (update.bio != null) 'bio': update.bio,
      if (update.location != null) 'location': update.location,
      if (update.website != null) 'website': _nullable(update.website),
      if (update.avatarUrl != null) 'avatar_url': _nullable(update.avatarUrl),
      if (update.coverUrl != null) 'cover_url': _nullable(update.coverUrl),
      if (update.avatarMediaId != null) 'avatar_media_id': update.avatarMediaId,
      if (update.coverMediaId != null) 'cover_media_id': update.coverMediaId,
    };
    return (await _client.patch<User>(
      '/me',
      data: data,
      decoder: (json) => User.fromJson(_map(json)),
    )).data;
  }

  @override
  Future<PaginatedResult<User>> getFollowers(String userId, {String? cursor}) =>
      _users('/users/$userId/followers', cursor);

  @override
  Future<PaginatedResult<User>> getFollowing(String userId, {String? cursor}) =>
      _users('/users/$userId/following', cursor);

  Future<PaginatedResult<User>> _users(String path, String? cursor) async {
    final response = await _client.get<List<User>>(
      path,
      query: {'cursor': ?cursor, 'limit': 20},
      decoder: (json) => (json as List)
          .map((item) => User.fromJson(_map(item)))
          .toList(growable: false),
    );
    return PaginatedResult(
      items: response.data,
      meta: response.meta ?? const PaginationMeta(hasMore: false),
    );
  }

  @override
  Future<void> follow(String userId) async {
    await _client.post<Object?>(
      '/users/$userId/follow',
      data: const {},
      decoder: (json) => json,
    );
  }

  @override
  Future<void> unfollow(String userId) =>
      _client.delete('/users/$userId/follow');

  String _username(String value) =>
      value.startsWith('@') ? value.substring(1) : value;
  String? _nullable(String? value) =>
      value == null || value.trim().isEmpty ? null : value.trim();
  Map<String, dynamic> _map(Object? value) =>
      Map<String, dynamic>.from(value as Map);
}
