import 'package:flutter/foundation.dart';

import '../core/api/api_exception.dart';
import '../core/repositories/repository_models.dart';
import '../core/repositories/post_repository.dart';
import '../core/repositories/user_repository.dart';
import '../models/auth_user.dart';
import '../models/user.dart';
import '../models/user_profile.dart';
import '../models/post.dart';
import 'profile_mock_data.dart';

class ProfileController extends ChangeNotifier {
  static const cacheTtl = Duration(minutes: 2);
  ProfileController({
    UserRepository? repository,
    PostRepository? postRepository,
    AuthUser? currentUser,
  }) : _repository = repository,
       _postRepository = postRepository,
       _currentUserId = currentUser?.id ?? ProfileMockData.currentUserId,
       _profiles = repository == null
           ? ProfileMockData.profiles
                 .map((profile) => profile.copyWith())
                 .toList()
           : [_placeholder(currentUser!)];

  final UserRepository? _repository;
  final PostRepository? _postRepository;
  final String _currentUserId;
  final List<UserProfile> _profiles;
  final Map<String, List<UserProfile>> _connections = {};
  bool _isLoading = false;
  String? _error;
  final Map<String, _ProfilePostsState> _postsByUser = {};
  final Map<String, DateTime> _profileLoadedAt = {};
  final Map<String, DateTime> _postsLoadedAt = {};
  String? _activeProfileId;

  List<UserProfile> get profiles => List.unmodifiable(_profiles);
  String get currentUserId => _currentUserId;
  bool get isLoading => _isLoading;
  String? get error => _error;
  List<Post> get profilePosts => postsFor(_activeProfileId ?? currentUserId);
  bool get isPostsLoading =>
      isPostsLoadingFor(_activeProfileId ?? currentUserId);
  String? get postsError => postsErrorFor(_activeProfileId ?? currentUserId);
  String? get nextCursor =>
      _postsByUser[_activeProfileId ?? currentUserId]?.nextCursor;
  bool get hasMorePosts =>
      _postsByUser[_activeProfileId ?? currentUserId]?.hasMore ?? false;
  UserProfile get currentProfile => profileById(currentUserId);

  UserProfile? profileOrNull(String? id) {
    final targetId = id ?? currentUserId;
    final normalized = targetId.replaceFirst(RegExp(r'^@'), '').toLowerCase();
    final index = _profiles.indexWhere(
      (profile) =>
          profile.id == targetId ||
          profile.username.replaceFirst(RegExp(r'^@'), '').toLowerCase() ==
              normalized,
    );
    return index >= 0 ? _profiles[index] : null;
  }

  List<Post> postsFor(String userId) =>
      _postsByUser[userId]?.posts ?? profileById(userId).posts;
  bool isPostsLoadingFor(String userId) =>
      _postsByUser[userId]?.isLoading ?? false;
  bool isLoadingMorePostsFor(String userId) =>
      _postsByUser[userId]?.isLoadingMore ?? false;
  String? postsErrorFor(String userId) => _postsByUser[userId]?.error;
  bool hasMorePostsFor(String userId) => _postsByUser[userId]?.hasMore ?? false;

  UserProfile profileById(String? id) {
    final targetId = id ?? currentUserId;
    return profileOrNull(targetId) ??
        (targetId == currentUserId
            ? _profiles.firstWhere((profile) => profile.id == currentUserId)
            : throw StateError('Profile $targetId has not been loaded'));
  }

  Future<void> loadProfile([String? id, bool force = false]) async {
    final targetId = id ?? currentUserId;
    _activeProfileId = targetId;
    final repository = _repository;
    if (repository == null) return;
    if (!force && _isFresh(_profileLoadedAt[targetId])) return;
    if (_isLoading) return;
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final user = await repository.getUser(targetId);
      _upsert(_fromUser(user));
      final loadedAt = DateTime.now();
      _profileLoadedAt[targetId] = loadedAt;
      _profileLoadedAt[user.id] = loadedAt;
    } on ApiException catch (exception) {
      _error = exception.error.message;
    } catch (error) {
      _logProfileFailure('load profile', error);
      _error = 'Không thể tải hồ sơ';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadProfileWithPosts([String? id]) async {
    final targetId = id ?? currentUserId;
    _activeProfileId = targetId;
    await loadProfile(targetId);
    if (_error != null) return;
    final loadedProfile = profileOrNull(targetId);
    if (loadedProfile == null) return;
    final canonicalId = loadedProfile.id;
    _activeProfileId = canonicalId;
    await loadPosts(canonicalId);
  }

  Future<void> loadPosts(
    String userId, {
    bool refresh = true,
    bool force = false,
  }) async {
    final repository = _postRepository;
    if (repository == null) return;
    _activeProfileId = userId;
    final state = _postsByUser.putIfAbsent(userId, () => _ProfilePostsState());
    if (state.isLoading || state.isLoadingMore) return;
    if (refresh && !force && _isFresh(_postsLoadedAt[userId])) return;
    if (!refresh && !state.hasMore) return;

    if (refresh) {
      state
        ..isLoading = true
        ..error = null;
      if (refresh) _postsLoadedAt[userId] = DateTime.now();
    } else {
      state.isLoadingMore = true;
    }
    notifyListeners();
    try {
      final result = await repository.getUserPosts(
        userId,
        cursor: refresh ? null : state.nextCursor,
      );
      final merged = refresh ? <Post>[] : List<Post>.from(state.posts);
      final ids = merged.map((post) => post.id).toSet();
      for (final post in result.items) {
        if (ids.add(post.id)) merged.add(post);
      }
      state
        ..posts = merged
        ..nextCursor = result.meta.nextCursor
        ..hasMore = result.meta.hasMore
        ..error = null;
      _syncProfilePostCount(
        userId,
        merged.length,
        onlyIfComplete: !state.hasMore,
      );
    } on ApiException catch (exception) {
      state.error = exception.error.message;
    } catch (error) {
      _logProfileFailure('load posts', error);
      state.error = 'Không thể tải bài viết';
    } finally {
      state
        ..isLoading = false
        ..isLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> refreshProfile(String userId) async {
    await loadProfile(userId, true);
    if (_error != null) return;
    final canonicalId = profileById(userId).id;
    _activeProfileId = canonicalId;
    await loadPosts(canonicalId, force: true);
  }

  bool _isFresh(DateTime? loadedAt) =>
      loadedAt != null && DateTime.now().difference(loadedAt) < cacheTtl;

  Future<void> togglePostLike(String userId, String postId) async {
    final repository = _postRepository;
    final state = _postsByUser[userId];
    if (repository == null || state == null) return;
    final index = state.posts.indexWhere((post) => post.id == postId);
    if (index < 0) return;
    final previous = state.posts[index];
    state.posts[index] = previous.copyWith(
      isLiked: !previous.isLiked,
      likeCount: previous.likeCount + (previous.isLiked ? -1 : 1),
    );
    notifyListeners();
    try {
      if (previous.isLiked) {
        await repository.unlikePost(postId);
      } else {
        await repository.likePost(postId);
      }
    } catch (error) {
      _logProfileFailure('toggle like', error);
      state.posts[index] = previous;
      state.error = 'Không thể cập nhật lượt thích';
      notifyListeners();
    }
  }

  Future<void> togglePostSave(String userId, String postId) async {
    final repository = _postRepository;
    final state = _postsByUser[userId];
    if (repository == null || state == null) return;
    final index = state.posts.indexWhere((post) => post.id == postId);
    if (index < 0) return;
    final previous = state.posts[index];
    state.posts[index] = previous.copyWith(isSaved: !previous.isSaved);
    notifyListeners();
    try {
      if (previous.isSaved) {
        await repository.unsavePost(postId);
      } else {
        await repository.savePost(postId);
      }
    } catch (error) {
      _logProfileFailure('toggle save', error);
      state.posts[index] = previous;
      state.error = 'Không thể cập nhật bài đã lưu';
      notifyListeners();
    }
  }

  Future<List<CommentSummary>> getComments(String postId) async {
    final repository = _postRepository;
    if (repository == null) return const [];
    final result = await repository.getComments(postId);
    return result.items;
  }

  Future<CommentSummary?> addComment(
    String userId,
    String postId,
    String content,
  ) async {
    final repository = _postRepository;
    if (repository == null) return null;
    try {
      final comment = await repository.addComment(postId, content);
      final state = _postsByUser[userId];
      final index = state?.posts.indexWhere((post) => post.id == postId) ?? -1;
      if (state != null && index >= 0) {
        state.posts[index] = state.posts[index].copyWith(
          commentCount: state.posts[index].commentCount + 1,
        );
        notifyListeners();
      }
      return comment;
    } catch (error) {
      _logProfileFailure('add comment', error);
      _error = 'Không thể gửi bình luận';
      notifyListeners();
      return null;
    }
  }

  Future<void> deletePost(String userId, String postId) async {
    final repository = _postRepository;
    final state = _postsByUser[userId];
    if (repository == null || state == null) return;
    final index = state.posts.indexWhere((post) => post.id == postId);
    if (index < 0) return;
    final removed = state.posts.removeAt(index);
    _changeProfilePostCount(userId, -1);
    notifyListeners();
    try {
      await repository.deletePost(postId);
    } catch (error) {
      _logProfileFailure('delete post', error);
      state.posts.insert(index, removed);
      _changeProfilePostCount(userId, 1);
      state.error = 'Không thể xóa bài viết';
      notifyListeners();
    }
  }

  void _changeProfilePostCount(String userId, int delta) {
    final index = _profiles.indexWhere((profile) => profile.id == userId);
    if (index < 0) return;
    final current = _profiles[index];
    _profiles[index] = current.copyWith(
      serverPostCount: (current.postCount + delta).clamp(0, 1 << 31).toInt(),
    );
  }

  void _syncProfilePostCount(
    String userId,
    int count, {
    required bool onlyIfComplete,
  }) {
    if (!onlyIfComplete) return;
    final index = _profiles.indexWhere((profile) => profile.id == userId);
    if (index >= 0) {
      _profiles[index] = _profiles[index].copyWith(serverPostCount: count);
    }
  }

  Future<void> toggleFollow(String profileId) async {
    if (profileId == currentUserId) return;
    final index = _profiles.indexWhere((profile) => profile.id == profileId);
    if (index < 0) return;
    final previous = _profiles[index];
    final following = !previous.isFollowing;
    _profiles[index] = previous.copyWith(
      isFollowing: following,
      followersCount: previous.followersCount + (following ? 1 : -1),
    );
    final currentIndex = _profiles.indexWhere(
      (profile) => profile.id == currentUserId,
    );
    if (currentIndex >= 0) {
      final current = _profiles[currentIndex];
      _profiles[currentIndex] = current.copyWith(
        followingCount: current.followingCount + (following ? 1 : -1),
      );
    }
    notifyListeners();

    final repository = _repository;
    if (repository == null) return;
    try {
      if (following) {
        await repository.follow(profileId);
      } else {
        await repository.unfollow(profileId);
      }
      await loadProfile(profileId);
    } on ApiException catch (exception) {
      _profiles[index] = previous;
      _error = exception.error.message;
      notifyListeners();
    } catch (error) {
      _logProfileFailure('toggle follow', error);
      _profiles[index] = previous;
      _error = 'Không thể cập nhật trạng thái theo dõi';
      notifyListeners();
    }
  }

  Future<bool> updateCurrentProfile({
    required String displayName,
    required String username,
    required String bio,
    required String location,
    required String website,
    required String avatarUrl,
    required String coverUrl,
    String? avatarMediaId,
    String? coverMediaId,
  }) async {
    final index = _profiles.indexWhere(
      (profile) => profile.id == currentUserId,
    );
    final current = _profiles[index];
    _profiles[index] = current.copyWith(
      displayName: displayName,
      username: username.startsWith('@') ? username : '@$username',
      bio: bio,
      location: location,
      website: website,
      avatarUrl: avatarUrl,
      coverUrl: coverUrl,
    );
    notifyListeners();

    final repository = _repository;
    if (repository == null) return true;
    try {
      final user = await repository.updateCurrentUser(
        UserProfileUpdate(
          displayName: displayName,
          username: username,
          bio: bio,
          location: location,
          website: website,
          avatarUrl: avatarUrl,
          coverUrl: coverUrl,
          avatarMediaId: avatarMediaId,
          coverMediaId: coverMediaId,
        ),
      );
      _upsert(_fromUser(user));
      notifyListeners();
      return true;
    } on ApiException catch (exception) {
      _profiles[index] = current;
      _error = exception.error.message;
      notifyListeners();
      return false;
    } catch (error) {
      _logProfileFailure('update profile', error);
      _profiles[index] = current;
      _error = 'Không thể cập nhật hồ sơ';
      notifyListeners();
      return false;
    }
  }

  List<UserProfile> followersFor(String profileId) =>
      _connections['followers:$profileId'] ??
      _profiles.where((profile) => profile.id != profileId).take(7).toList();

  List<UserProfile> followingFor(String profileId) {
    final loaded = _connections['following:$profileId'];
    if (loaded != null) return loaded;
    final followed = _profiles
        .where((profile) => profile.id != profileId && profile.isFollowing)
        .toList();
    return followed.isNotEmpty
        ? followed
        : _profiles
              .where((profile) => profile.id != profileId)
              .take(4)
              .toList();
  }

  Future<void> loadConnections(
    String profileId, {
    required bool followers,
  }) async {
    final repository = _repository;
    if (repository == null) return;
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final result = followers
          ? await repository.getFollowers(profileId)
          : await repository.getFollowing(profileId);
      final profiles = result.items.map(_fromUser).toList(growable: false);
      _connections['${followers ? 'followers' : 'following'}:$profileId'] =
          profiles;
      for (final profile in profiles) {
        _upsert(profile);
      }
    } catch (error) {
      _logProfileFailure('load connections', error);
      _error = 'Không thể tải danh sách kết nối';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void _upsert(UserProfile profile) {
    final index = _profiles.indexWhere((item) => item.id == profile.id);
    if (index < 0) {
      _profiles.add(profile);
    } else {
      _profiles[index] = profile;
    }
  }

  UserProfile _fromUser(User user) => UserProfile(
    id: user.id,
    displayName: user.displayName,
    username: '@${user.username}',
    avatarUrl: user.avatarUrl,
    coverUrl: user.coverUrl,
    bio: user.bio,
    location: user.location,
    website: user.website,
    isVerified: user.isVerified,
    isFollowing: user.isFollowing,
    isCurrentUser: user.id == currentUserId,
    followersCount: user.followersCount,
    followingCount: user.followingCount,
    serverPostCount: user.postCount,
    posts: const [],
    media: const [],
    productIds: const [],
    joinedAt: '${user.createdAt.month}/${user.createdAt.year}',
  );

  static UserProfile _placeholder(AuthUser user) => UserProfile(
    id: user.id,
    displayName: user.displayName,
    username: '@${user.username}',
    avatarUrl: user.avatarUrl,
    coverUrl: '',
    bio: '',
    location: '',
    website: '',
    followersCount: 0,
    followingCount: 0,
    serverPostCount: 0,
    posts: const [],
    media: const [],
    productIds: const [],
    isCurrentUser: true,
  );
}

void _logProfileFailure(String operation, Object error) {
  debugPrint('[Profile] $operation failed (${error.runtimeType})');
}

class _ProfilePostsState {
  List<Post> posts = [];
  bool isLoading = false;
  bool isLoadingMore = false;
  String? error;
  String? nextCursor;
  bool hasMore = false;
}
