import '../../core/api/api_client.dart';
import '../../core/api/pagination_meta.dart';
import '../../core/repositories/post_repository.dart';
import '../../core/repositories/repository_models.dart';
import '../../models/post.dart';

class PostRepositoryImpl implements PostRepository {
  PostRepositoryImpl(this._client);
  final ApiClient _client;

  @override
  Future<PaginatedResult<Post>> getFeed({String? cursor}) async {
    final response = await _client.get<List<Post>>(
      '/feed',
      query: {'cursor': ?cursor, 'limit': 20},
      decoder: (json) => (json as List)
          .map((item) => Post.fromJson(_map(item)))
          .toList(growable: false),
    );
    return PaginatedResult(
      items: response.data,
      meta: response.meta ?? const PaginationMeta(hasMore: false),
    );
  }

  @override
  Future<PaginatedResult<Post>> getUserPosts(
    String userId, {
    String? cursor,
  }) async {
    final response = await _client.get<List<Post>>(
      '/users/$userId/posts',
      query: {'cursor': ?cursor, 'limit': 20},
      decoder: (json) => (json as List)
          .map((item) => Post.fromJson(_map(item)))
          .toList(growable: false),
    );
    return PaginatedResult(
      items: response.data,
      meta: response.meta ?? const PaginationMeta(hasMore: false),
    );
  }

  @override
  Future<Post> getPost(String id) async => (await _client.get<Post>(
    '/posts/$id',
    decoder: (json) => Post.fromJson(_map(json)),
  )).data;

  @override
  Future<Post> createPost(CreatePostInput input) async =>
      (await _client.post<Post>(
        '/posts',
        data: {
          'content': input.content,
          'visibility': input.visibility.name,
          'media_ids': input.mediaIds,
        },
        decoder: (json) => Post.fromJson(_map(json)),
      )).data;

  @override
  Future<Post> updatePost(
    String id, {
    String? content,
    PostVisibility? visibility,
  }) async => (await _client.patch<Post>(
    '/posts/$id',
    data: {'content': ?content, 'visibility': ?visibility?.name},
    decoder: (json) => Post.fromJson(_map(json)),
  )).data;

  @override
  Future<void> deletePost(String id) => _client.delete('/posts/$id');
  @override
  Future<void> likePost(String id) async {
    await _client.post<Object?>(
      '/posts/$id/like',
      data: const {},
      decoder: (json) => json,
    );
  }

  @override
  Future<void> unlikePost(String id) => _client.delete('/posts/$id/like');
  @override
  Future<void> savePost(String id) async {
    await _client.post<Object?>(
      '/posts/$id/save',
      data: const {},
      decoder: (json) => json,
    );
  }

  @override
  Future<void> unsavePost(String id) => _client.delete('/posts/$id/save');

  @override
  Future<Post> repostPost(String id) async => (await _client.post<Post>(
    '/posts/$id/repost',
    data: const {},
    decoder: (json) => Post.fromJson(_map(json)),
  )).data;

  @override
  Future<void> undoRepost(String id) => _client.delete('/posts/$id/repost');

  @override
  Future<Post> quotePost(
    String id,
    String content, {
    PostVisibility visibility = PostVisibility.public,
  }) async => (await _client.post<Post>(
    '/posts/$id/quote',
    data: {'content': content, 'visibility': visibility.name},
    decoder: (json) => Post.fromJson(_map(json)),
  )).data;

  @override
  Future<PaginatedResult<CommentSummary>> getComments(
    String postId, {
    String? cursor,
  }) async {
    final response = await _client.get<List<CommentSummary>>(
      '/posts/$postId/comments',
      query: {'cursor': ?cursor, 'limit': 20},
      decoder: (json) => (json as List)
          .map((item) => CommentSummary.fromJson(_map(item)))
          .toList(growable: false),
    );
    return PaginatedResult(
      items: response.data,
      meta: response.meta ?? const PaginationMeta(hasMore: false),
    );
  }

  @override
  Future<CommentSummary> addComment(
    String postId,
    String content, {
    String? parentCommentId,
  }) async => (await _client.post<CommentSummary>(
    '/posts/$postId/comments',
    data: {'content': content, 'parent_comment_id': ?parentCommentId},
    decoder: (json) => CommentSummary.fromJson(_map(json)),
  )).data;

  Map<String, dynamic> _map(Object? value) =>
      Map<String, dynamic>.from(value as Map);
}
