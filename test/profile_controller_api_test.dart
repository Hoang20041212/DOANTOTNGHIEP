import 'package:flutter_test/flutter_test.dart';
import 'package:social_commerce_app/core/api/api_error.dart';
import 'package:social_commerce_app/core/api/api_exception.dart';
import 'package:social_commerce_app/core/api/pagination_meta.dart';
import 'package:social_commerce_app/core/repositories/repository_models.dart';
import 'package:social_commerce_app/core/repositories/post_repository.dart';
import 'package:social_commerce_app/core/repositories/user_repository.dart';
import 'package:social_commerce_app/data/profile_controller.dart';
import 'package:social_commerce_app/models/auth_user.dart';
import 'package:social_commerce_app/models/user.dart';
import 'package:social_commerce_app/models/post.dart';

void main() {
  const authUser = AuthUser(
    id: 'current',
    displayName: 'Current',
    username: 'current',
    email: 'current@lume.vn',
    avatarUrl: '',
  );

  test('loads current and other profile from API repository', () async {
    final controller = ProfileController(
      repository: _FakeUserRepository(),
      currentUser: authUser,
    );
    addTearDown(controller.dispose);
    await controller.loadProfile();
    await controller.loadProfile('other');
    expect(controller.currentProfile.displayName, 'Current API');
    expect(controller.currentProfile.postCount, 4);
    expect(controller.profileById('other').displayName, 'Other API');
  });

  test('follow and unfollow update API-backed state', () async {
    final repository = _FakeUserRepository();
    final controller = ProfileController(
      repository: repository,
      currentUser: authUser,
    );
    addTearDown(controller.dispose);
    await controller.loadProfile('other');
    await controller.toggleFollow('other');
    expect(repository.followCalls, 1);
    expect(controller.profileById('other').isFollowing, isTrue);
    await controller.toggleFollow('other');
    expect(repository.unfollowCalls, 1);
    expect(controller.profileById('other').isFollowing, isFalse);
  });

  test('updates current profile from repository response', () async {
    final repository = _FakeUserRepository();
    final controller = ProfileController(
      repository: repository,
      currentUser: authUser,
    );
    addTearDown(controller.dispose);
    await controller.loadProfile();
    final success = await controller.updateCurrentProfile(
      displayName: 'Tên mới',
      username: '@ten.moi',
      bio: 'Bio mới',
      location: 'Đà Nẵng',
      website: 'https://lume.vn',
      avatarUrl: '',
      coverUrl: '',
      avatarMediaId: 'avatar-media',
      coverMediaId: 'cover-media',
    );
    expect(success, isTrue);
    expect(controller.currentProfile.displayName, 'Tên mới');
    expect(controller.currentProfile.username, '@ten.moi');
    expect(repository.lastUpdate?.avatarMediaId, 'avatar-media');
    expect(repository.lastUpdate?.coverMediaId, 'cover-media');
  });

  test('loads follower and following lists', () async {
    final controller = ProfileController(
      repository: _FakeUserRepository(),
      currentUser: authUser,
    );
    addTearDown(controller.dispose);
    await controller.loadConnections('current', followers: true);
    await controller.loadConnections('current', followers: false);
    expect(controller.followersFor('current').single.id, 'other');
    expect(controller.followingFor('current').single.id, 'other');
  });

  test('profile API failure exposes friendly error state', () async {
    final repository = _FakeUserRepository()..fail = true;
    final controller = ProfileController(
      repository: repository,
      currentUser: authUser,
    );
    addTearDown(controller.dispose);
    await controller.loadProfile();
    expect(controller.error, 'Máy chủ tạm thời không khả dụng');
    expect(controller.currentProfile.id, 'current');
  });

  test('loads posts with canonical user id returned by profile API', () async {
    final posts = _FakePostRepository();
    final controller = ProfileController(
      repository: _FakeUserRepository(),
      postRepository: posts,
      currentUser: authUser,
    );
    addTearDown(controller.dispose);

    await controller.loadProfileWithPosts('@other');

    expect(posts.requestedUserIds, ['other']);
    expect(controller.postsFor('other').single.authorId, 'other');
    expect(controller.postsErrorFor('other'), isNull);
  });

  test(
    'keeps profile post lists isolated and deduplicates pagination',
    () async {
      final posts = _FakePostRepository();
      final controller = ProfileController(
        repository: _FakeUserRepository(),
        postRepository: posts,
        currentUser: authUser,
      );
      addTearDown(controller.dispose);

      await controller.loadProfileWithPosts('current');
      await controller.loadPosts('current', refresh: false);
      await controller.loadProfileWithPosts('other');

      expect(controller.postsFor('current').map((post) => post.id), [
        'current-1',
        'current-2',
      ]);
      expect(controller.postsFor('other').map((post) => post.id), ['other-1']);
    },
  );

  test('post API failure is not exposed as an empty success', () async {
    final posts = _FakePostRepository()..fail = true;
    final controller = ProfileController(
      repository: _FakeUserRepository(),
      postRepository: posts,
      currentUser: authUser,
    );
    addTearDown(controller.dispose);

    await controller.loadProfileWithPosts('current');

    expect(controller.postsFor('current'), isEmpty);
    expect(controller.postsErrorFor('current'), isNotNull);
  });

  test('adding a comment updates the profile post count', () async {
    final controller = ProfileController(
      repository: _FakeUserRepository(),
      postRepository: _FakePostRepository(),
      currentUser: authUser,
    );
    addTearDown(controller.dispose);
    await controller.loadProfileWithPosts('current');

    final comment = await controller.addComment(
      'current',
      'current-1',
      'Profile comment',
    );

    expect(comment?.content, 'Profile comment');
    expect(controller.postsFor('current').single.commentCount, 1);
  });
}

class _FakePostRepository implements PostRepository {
  bool fail = false;
  final List<String> requestedUserIds = [];

  @override
  Future<PaginatedResult<Post>> getUserPosts(
    String userId, {
    String? cursor,
  }) async {
    requestedUserIds.add(userId);
    if (fail) throw Exception('offline');
    final items = cursor == null
        ? [_post('$userId-1', userId)]
        : [_post('$userId-1', userId), _post('$userId-2', userId)];
    return PaginatedResult(
      items: items,
      meta: PaginationMeta(
        nextCursor: cursor == null && userId == 'current' ? 'next' : null,
        hasMore: cursor == null && userId == 'current',
      ),
    );
  }

  @override
  Future<void> deletePost(String id) async {}
  @override
  Future<PaginatedResult<Post>> getFeed({String? cursor}) =>
      throw UnimplementedError();
  @override
  Future<Post> getPost(String id) => throw UnimplementedError();
  @override
  Future<Post> createPost(CreatePostInput input) => throw UnimplementedError();
  @override
  Future<Post> updatePost(
    String id, {
    String? content,
    PostVisibility? visibility,
  }) => throw UnimplementedError();
  @override
  Future<void> likePost(String id) async {}
  @override
  Future<void> unlikePost(String id) async {}
  @override
  Future<void> savePost(String id) async {}
  @override
  Future<void> unsavePost(String id) async {}
  @override
  Future<Post> repostPost(String id) => throw UnimplementedError();
  @override
  Future<void> undoRepost(String id) async {}
  @override
  Future<Post> quotePost(
    String id,
    String content, {
    PostVisibility visibility = PostVisibility.public,
  }) => throw UnimplementedError();
  @override
  Future<PaginatedResult<CommentSummary>> getComments(
    String postId, {
    String? cursor,
  }) async =>
      const PaginatedResult(items: [], meta: PaginationMeta(hasMore: false));
  @override
  Future<CommentSummary> addComment(
    String postId,
    String content, {
    String? parentCommentId,
  }) async => CommentSummary(
    id: 'comment-1',
    postId: postId,
    userId: 'current',
    content: content,
    likeCount: 0,
    createdAt: DateTime(2026),
  );
}

Post _post(String id, String authorId) => Post(
  id: id,
  authorId: authorId,
  userName: authorId,
  userHandle: '@$authorId',
  avatarUrl: '',
  timeAgo: 'now',
  content: 'Post $id',
  mediaUrl: '',
  mediaType: PostMediaType.image,
  likeCount: 0,
  commentCount: 0,
  shareCount: 0,
);

class _FakeUserRepository implements UserRepository {
  bool fail = false;
  bool following = false;
  int followCalls = 0;
  int unfollowCalls = 0;
  UserProfileUpdate? lastUpdate;

  @override
  Future<User> getUser(String id) async {
    if (fail) {
      throw const ApiException(
        error: ApiError(
          message: 'Máy chủ tạm thời không khả dụng',
          code: 'SERVER_ERROR',
        ),
      );
    }
    final canonicalId = id.replaceFirst('@', '');
    return _user(
      canonicalId,
      displayName: canonicalId == 'current' ? 'Current API' : 'Other API',
      isFollowing: canonicalId == 'other' && following,
    );
  }

  @override
  Future<void> follow(String userId) async {
    followCalls++;
    following = true;
  }

  @override
  Future<void> unfollow(String userId) async {
    unfollowCalls++;
    following = false;
  }

  @override
  Future<User> updateCurrentUser(UserProfileUpdate update) async {
    lastUpdate = update;
    return _user(
      'current',
      displayName: update.displayName ?? 'Current API',
      username: update.username?.replaceFirst('@', '') ?? 'current',
      bio: update.bio ?? '',
    );
  }

  @override
  Future<PaginatedResult<User>> getFollowers(
    String userId, {
    String? cursor,
  }) async => PaginatedResult(
    items: [_user('other', displayName: 'Other API')],
    meta: const PaginationMeta(hasMore: false),
  );

  @override
  Future<PaginatedResult<User>> getFollowing(String userId, {String? cursor}) =>
      getFollowers(userId, cursor: cursor);
}

User _user(
  String id, {
  required String displayName,
  String? username,
  String bio = '',
  bool isFollowing = false,
}) => User(
  id: id,
  username: username ?? id,
  email: '$id@lume.vn',
  displayName: displayName,
  avatarUrl: '',
  bio: bio,
  coverUrl: '',
  location: '',
  website: '',
  isVerified: false,
  accountStatus: 'active',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
  followersCount: 2,
  followingCount: 3,
  postCount: 4,
  isFollowing: isFollowing,
);
