import 'package:flutter/foundation.dart';

import '../core/api/api_exception.dart';
import '../core/repositories/post_repository.dart';
import '../core/repositories/repository_models.dart';
import '../models/post.dart';

class FeedController extends ChangeNotifier {
  FeedController(this._repository);

  final PostRepository _repository;
  final List<Post> _posts = [];
  final Map<String, ValueNotifier<Post>> _postNotifiers = {};
  final Set<String> _pendingActions = {};
  bool _isLoading = false;
  bool _isRefreshing = false;
  bool _isLoadingMore = false;
  String? _error;
  String? _nextCursor;
  bool _hasMore = true;
  String? _requestedCursor;

  List<Post> get posts => List.unmodifiable(_posts);
  bool get isLoading => _isLoading;
  bool get isRefreshing => _isRefreshing;
  bool get isLoadingMore => _isLoadingMore;
  String? get error => _error;
  String? get nextCursor => _nextCursor;
  bool get hasMore => _hasMore;
  ValueListenable<Post> postListenable(Post post) =>
      _postNotifiers.putIfAbsent(post.id, () => ValueNotifier<Post>(post));

  Future<void> loadInitial() async {
    if (_isLoading || _posts.isNotEmpty) return;
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await _replaceFeed();
    } catch (error) {
      _error = _message(error, 'Không thể tải bảng tin');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> refresh() async {
    if (_isRefreshing) return;
    _isRefreshing = true;
    _error = null;
    notifyListeners();
    try {
      await _replaceFeed();
    } catch (error) {
      _error = _message(error, 'Không thể tải bảng tin');
    } finally {
      _isRefreshing = false;
      notifyListeners();
    }
  }

  Future<void> _replaceFeed() async {
    final result = await _repository.getFeed();
    _posts
      ..clear()
      ..addAll(_unique(result.items));
    for (final post in _posts) {
      _publish(post);
    }
    _nextCursor = result.meta.nextCursor;
    _hasMore = result.meta.hasMore;
    _requestedCursor = null;
  }

  Future<void> loadMore() async {
    final cursor = _nextCursor;
    if (_isLoadingMore ||
        !_hasMore ||
        cursor == null ||
        cursor == _requestedCursor) {
      return;
    }
    _isLoadingMore = true;
    _requestedCursor = cursor;
    notifyListeners();
    try {
      final result = await _repository.getFeed(cursor: cursor);
      final known = _posts.map((post) => post.id).toSet();
      _posts.addAll(result.items.where((post) => known.add(post.id)));
      _nextCursor = result.meta.nextCursor;
      _hasMore = result.meta.hasMore;
    } catch (error) {
      _error = _message(error, 'Không thể tải thêm bài viết');
      _requestedCursor = null;
    } finally {
      _isLoadingMore = false;
      notifyListeners();
    }
  }

  Future<bool> createPost(CreatePostInput input) async {
    try {
      final post = await _repository.createPost(input);
      _posts.removeWhere((item) => item.id == post.id);
      _posts.insert(0, post);
      _error = null;
      notifyListeners();
      return true;
    } catch (error) {
      _error = _message(error, 'Không thể đăng bài');
      notifyListeners();
      return false;
    }
  }

  Future<void> toggleLike(String id) => _optimistic(
    id,
    update: (post) => post.copyWith(
      isLiked: !post.isLiked,
      likeCount: post.likeCount + (post.isLiked ? -1 : 1),
    ),
    request: (post) =>
        post.isLiked ? _repository.unlikePost(id) : _repository.likePost(id),
    fallback: 'Không thể cập nhật lượt thích',
  );

  Future<void> toggleSave(String id) => _optimistic(
    id,
    update: (post) => post.copyWith(isSaved: !post.isSaved),
    request: (post) =>
        post.isSaved ? _repository.unsavePost(id) : _repository.savePost(id),
    fallback: 'Không thể cập nhật bài đã lưu',
  );

  Future<void> toggleRepost(String id) => _optimistic(
    id,
    update: (post) => post.copyWith(
      isReposted: !post.isReposted,
      shareCount: post.shareCount + (post.isReposted ? -1 : 1),
    ),
    request: (post) => post.isReposted
        ? _repository.undoRepost(id)
        : _repository.repostPost(id).then((_) {}),
    fallback: 'Không thể cập nhật lượt đăng lại',
  );

  Future<bool> quotePost(
    String id,
    String content, {
    PostVisibility visibility = PostVisibility.public,
  }) async {
    try {
      final quote = await _repository.quotePost(
        id,
        content,
        visibility: visibility,
      );
      _posts.insert(0, quote);
      final index = _posts.indexWhere((post) => post.id == id);
      if (index >= 0) {
        _posts[index] = _posts[index].copyWith(
          shareCount: _posts[index].shareCount + 1,
        );
        _publish(_posts[index]);
      }
      notifyListeners();
      return true;
    } catch (error) {
      _error = _message(error, 'Không thể trích dẫn bài viết');
      notifyListeners();
      return false;
    }
  }

  Future<void> _optimistic(
    String id, {
    required Post Function(Post) update,
    required Future<void> Function(Post) request,
    required String fallback,
  }) async {
    final index = _posts.indexWhere((post) => post.id == id);
    if (index < 0) return;
    final actionKey = '$fallback:$id';
    if (!_pendingActions.add(actionKey)) return;
    final previous = _posts[index];
    _posts[index] = update(previous);
    _publish(_posts[index]);
    try {
      await request(previous);
    } catch (error) {
      final rollbackIndex = _posts.indexWhere((post) => post.id == id);
      if (rollbackIndex >= 0) {
        _posts[rollbackIndex] = previous;
        _publish(previous);
      }
      _error = _message(error, fallback);
      notifyListeners();
    } finally {
      _pendingActions.remove(actionKey);
    }
  }

  Future<List<CommentSummary>> getComments(String postId) async {
    final result = await _repository.getComments(postId);
    return result.items;
  }

  Future<CommentSummary?> addComment(String postId, String content) async {
    try {
      final comment = await _repository.addComment(postId, content);
      final index = _posts.indexWhere((post) => post.id == postId);
      if (index >= 0) {
        _posts[index] = _posts[index].copyWith(
          commentCount: _posts[index].commentCount + 1,
        );
        _publish(_posts[index]);
      }
      return comment;
    } catch (error) {
      _error = _message(error, 'Không thể gửi bình luận');
      notifyListeners();
      return null;
    }
  }

  Future<void> deletePost(String id) async {
    try {
      await _repository.deletePost(id);
      _posts.removeWhere((post) => post.id == id);
      notifyListeners();
    } catch (error) {
      _error = _message(error, 'Không thể xóa bài viết');
      notifyListeners();
    }
  }

  List<Post> _unique(List<Post> posts) {
    final ids = <String>{};
    return posts.where((post) => ids.add(post.id)).toList(growable: false);
  }

  String _message(Object error, String fallback) =>
      error is ApiException ? error.error.message : fallback;

  void _publish(Post post) {
    final notifier = _postNotifiers[post.id];
    if (notifier == null) {
      _postNotifiers[post.id] = ValueNotifier<Post>(post);
    } else if (!identical(notifier.value, post)) {
      notifier.value = post;
    }
  }

  @override
  void dispose() {
    for (final notifier in _postNotifiers.values) {
      notifier.dispose();
    }
    super.dispose();
  }
}
