import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:social_commerce_app/core/api/api_error.dart';
import 'package:social_commerce_app/core/api/api_exception.dart';
import 'package:social_commerce_app/core/api/pagination_meta.dart';
import 'package:social_commerce_app/core/repositories/post_repository.dart';
import 'package:social_commerce_app/core/repositories/repository_models.dart';
import 'package:social_commerce_app/data/feed_controller.dart';
import 'package:social_commerce_app/models/post.dart';

void main() {
  test('exposes loading state while the initial request is pending', () async {
    final repository = _FakePostRepository()
      ..feedCompleter = Completer<PaginatedResult<Post>>();
    final controller = FeedController(repository);
    addTearDown(controller.dispose);

    final request = controller.loadInitial();
    expect(controller.isLoading, isTrue);
    repository.feedCompleter!.complete(
      PaginatedResult(
        items: repository.firstPage,
        meta: const PaginationMeta(nextCursor: 'next', hasMore: true),
      ),
    );
    await request;
    expect(controller.isLoading, isFalse);
  });

  test('initial feed success and retry after error', () async {
    final repository = _FakePostRepository()..failFeed = true;
    final controller = FeedController(repository);
    addTearDown(controller.dispose);
    await controller.loadInitial();
    expect(controller.error, 'Không thể tải bảng tin');
    expect(controller.posts, isEmpty);

    repository.failFeed = false;
    await controller.refresh();
    expect(controller.error, isNull);
    expect(controller.posts.map((post) => post.id), ['post-1', 'post-2']);
  });

  test(
    'pagination does not duplicate posts or request the same cursor',
    () async {
      final repository = _FakePostRepository();
      final controller = FeedController(repository);
      addTearDown(controller.dispose);
      await controller.loadInitial();
      await Future.wait([controller.loadMore(), controller.loadMore()]);
      expect(controller.posts.map((post) => post.id), [
        'post-1',
        'post-2',
        'post-3',
      ]);
      expect(repository.feedCalls, 2);
      expect(controller.hasMore, isFalse);
    },
  );

  test('create post inserts at the beginning', () async {
    final controller = FeedController(_FakePostRepository());
    addTearDown(controller.dispose);
    await controller.loadInitial();
    expect(
      await controller.createPost(const CreatePostInput(content: 'Mới')),
      isTrue,
    );
    expect(controller.posts.first.id, 'created');
  });

  test('like is optimistic and rolls back on failure', () async {
    final repository = _FakePostRepository();
    final controller = FeedController(repository);
    addTearDown(controller.dispose);
    await controller.loadInitial();
    repository.failLike = true;
    final request = controller.toggleLike('post-1');
    expect(controller.posts.first.isLiked, isTrue);
    expect(controller.posts.first.likeCount, 2);
    await request;
    expect(controller.posts.first.isLiked, isFalse);
    expect(controller.posts.first.likeCount, 1);
  });

  test(
    'like/save/comment persist through repository and update state',
    () async {
      final repository = _FakePostRepository();
      final controller = FeedController(repository);
      addTearDown(controller.dispose);
      await controller.loadInitial();
      await controller.toggleLike('post-1');
      await controller.toggleSave('post-1');
      final comment = await controller.addComment('post-1', 'Xin chào');
      expect(controller.posts.first.isLiked, isTrue);
      expect(controller.posts.first.isSaved, isTrue);
      expect(controller.posts.first.commentCount, 1);
      expect(comment?.content, 'Xin chào');
      expect(repository.likeCalls, 1);
      expect(repository.saveCalls, 1);

      await controller.toggleLike('post-1');
      await controller.toggleSave('post-1');
      expect(controller.posts.first.isLiked, isFalse);
      expect(controller.posts.first.isSaved, isFalse);
      expect(repository.unlikeCalls, 1);
      expect(repository.unsaveCalls, 1);
    },
  );

  test('pull refresh resets cursor and latest dataset', () async {
    final repository = _FakePostRepository();
    final controller = FeedController(repository);
    addTearDown(controller.dispose);
    await controller.loadInitial();
    repository.firstPage = [_post('newest')];
    await controller.refresh();
    expect(controller.posts.single.id, 'newest');
    expect(controller.nextCursor, 'next');
  });
}

Post _post(String id) => Post(
  id: id,
  userName: 'Demo',
  userHandle: '@demo',
  avatarUrl: '',
  timeAgo: 'Vừa xong',
  content: id,
  mediaUrl: '',
  mediaType: PostMediaType.image,
  likeCount: id == 'post-1' ? 1 : 0,
  commentCount: 0,
  shareCount: 0,
  authorId: 'user-1',
);

class _FakePostRepository implements PostRepository {
  @override
  Future<PaginatedResult<Post>> getUserPosts(String userId, {String? cursor}) =>
      getFeed(cursor: cursor);

  List<Post> firstPage = [_post('post-1'), _post('post-2')];
  bool failFeed = false;
  bool failLike = false;
  int feedCalls = 0;
  int likeCalls = 0;
  int saveCalls = 0;
  int unlikeCalls = 0;
  int unsaveCalls = 0;
  Completer<PaginatedResult<Post>>? feedCompleter;

  @override
  Future<PaginatedResult<Post>> getFeed({String? cursor}) async {
    feedCalls++;
    if (failFeed) {
      throw const ApiException(
        error: ApiError(
          message: 'Không thể tải bảng tin',
          code: 'SERVER_ERROR',
        ),
      );
    }
    if (cursor == null && feedCompleter != null) {
      return feedCompleter!.future;
    }
    if (cursor != null) {
      return PaginatedResult(
        items: [_post('post-2'), _post('post-3')],
        meta: const PaginationMeta(hasMore: false),
      );
    }
    return PaginatedResult(
      items: firstPage,
      meta: const PaginationMeta(nextCursor: 'next', hasMore: true),
    );
  }

  @override
  Future<Post> createPost(CreatePostInput input) async =>
      _post('created').copyWith(content: input.content);
  @override
  Future<void> likePost(String id) async {
    likeCalls++;
    if (failLike) {
      throw StateError('network');
    }
  }

  @override
  Future<void> unlikePost(String id) async => unlikeCalls++;
  @override
  Future<void> savePost(String id) async => saveCalls++;
  @override
  Future<void> unsavePost(String id) async => unsaveCalls++;
  @override
  Future<Post> repostPost(String id) async => _post('repost');
  @override
  Future<void> undoRepost(String id) async {}
  @override
  Future<Post> quotePost(
    String id,
    String content, {
    PostVisibility visibility = PostVisibility.public,
  }) async => _post('quote').copyWith(content: content);
  @override
  Future<CommentSummary> addComment(
    String postId,
    String content, {
    String? parentCommentId,
  }) async => CommentSummary(
    id: 'comment',
    postId: postId,
    userId: 'user-1',
    content: content,
    likeCount: 0,
    createdAt: DateTime.now(),
  );
  @override
  Future<void> deletePost(String id) async {}
  @override
  Future<PaginatedResult<CommentSummary>> getComments(
    String postId, {
    String? cursor,
  }) async =>
      const PaginatedResult(items: [], meta: PaginationMeta(hasMore: false));
  @override
  Future<Post> getPost(String id) async => _post(id);
  @override
  Future<Post> updatePost(
    String id, {
    String? content,
    PostVisibility? visibility,
  }) async => _post(id).copyWith(content: content);
}
