import '../../models/user.dart';
import 'repository_models.dart';

abstract interface class UserRepository {
  Future<User> getUser(String id);
  Future<User> updateCurrentUser(UserProfileUpdate update);
  Future<PaginatedResult<User>> getFollowers(String userId, {String? cursor});
  Future<PaginatedResult<User>> getFollowing(String userId, {String? cursor});
  Future<void> follow(String userId);
  Future<void> unfollow(String userId);
}
