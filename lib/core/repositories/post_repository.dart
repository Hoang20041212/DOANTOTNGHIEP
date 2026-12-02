import '../../models/post.dart';
import 'repository_models.dart';

abstract interface class PostRepository {
  Future<PaginatedResult<Post>> getFeed({String? cursor});
  Future<PaginatedResult<Post>> getUserPosts(String userId, {String? cursor});
  Future<Post> getPost(String id);
  Future<Post> createPost(CreatePostInput input);
  Future<Post> updatePost(
    String id, {
    String? content,
    PostVisibility? visibility,
  });
  Future<void> deletePost(String id);
  Future<void> likePost(String id);
  Future<void> unlikePost(String id);
  Future<void> savePost(String id);
  Future<void> unsavePost(String id);
  Future<Post> repostPost(String id);
  Future<void> undoRepost(String id);
  Future<Post> quotePost(
    String id,
    String content, {
    PostVisibility visibility = PostVisibility.public,
  });
  Future<PaginatedResult<CommentSummary>> getComments(
    String postId, {
    String? cursor,
  });
  Future<CommentSummary> addComment(
    String postId,
    String content, {
    String? parentCommentId,
  });
}
