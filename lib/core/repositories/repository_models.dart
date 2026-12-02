import '../api/pagination_meta.dart';

class PaginatedResult<T> {
  const PaginatedResult({required this.items, required this.meta});

  final List<T> items;
  final PaginationMeta meta;
}

class LoginInput {
  const LoginInput({required this.identifier, required this.password});

  final String identifier;
  final String password;
}

class RegisterInput {
  const RegisterInput({
    required this.displayName,
    required this.username,
    required this.email,
    required this.password,
  });

  final String displayName;
  final String username;
  final String email;
  final String password;
}

class UserProfileUpdate {
  const UserProfileUpdate({
    this.displayName,
    this.username,
    this.avatarUrl,
    this.bio,
    this.coverUrl,
    this.avatarMediaId,
    this.coverMediaId,
    this.location,
    this.website,
  });

  final String? displayName;
  final String? username;
  final String? avatarUrl;
  final String? bio;
  final String? coverUrl;
  final String? avatarMediaId;
  final String? coverMediaId;
  final String? location;
  final String? website;
}

enum PostVisibility { public, followers, private }

class CreatePostInput {
  const CreatePostInput({
    required this.content,
    this.visibility = PostVisibility.public,
    this.mediaIds = const <String>[],
  });

  final String content;
  final PostVisibility visibility;
  final List<String> mediaIds;
}

class CommentSummary {
  const CommentSummary({
    required this.id,
    required this.postId,
    required this.userId,
    required this.content,
    required this.likeCount,
    required this.createdAt,
    this.parentCommentId,
    this.authorName = '',
    this.authorAvatarUrl = '',
    this.mentionUserIds = const {},
  });

  final String id;
  final String postId;
  final String userId;
  final String? parentCommentId;
  final String content;
  final int likeCount;
  final DateTime createdAt;
  final String authorName;
  final String authorAvatarUrl;
  final Map<String, String> mentionUserIds;

  factory CommentSummary.fromJson(Map<String, dynamic> json) {
    final author = Map<String, dynamic>.from(
      json['author'] as Map? ?? const {},
    );
    return CommentSummary(
      id: json['id'].toString(),
      postId: json['post_id'].toString(),
      userId: author['id']?.toString() ?? '',
      parentCommentId: json['parent_comment_id']?.toString(),
      content: json['content']?.toString() ?? '',
      likeCount: json['like_count'] is int
          ? json['like_count'] as int
          : int.tryParse(json['like_count']?.toString() ?? '') ?? 0,
      createdAt:
          DateTime.tryParse(json['created_at']?.toString() ?? '')?.toLocal() ??
          DateTime.now(),
      authorName: author['display_name']?.toString() ?? '',
      authorAvatarUrl: author['avatar_url']?.toString() ?? '',
      mentionUserIds: {
        for (final item in json['mentions'] as List? ?? const [])
          if (item is Map &&
              item['username'] != null &&
              item['user_id'] != null)
            item['username'].toString().toLowerCase(): item['user_id']
                .toString(),
      },
    );
  }
}

class SendMessageInput {
  const SendMessageInput({
    required this.type,
    this.content,
    this.mediaId,
    this.replyToMessageId,
    this.sharedPostId,
  });

  final String type;
  final String? content;
  final String? mediaId;
  final String? replyToMessageId;
  final String? sharedPostId;
}

class ProductQuery {
  const ProductQuery({
    this.cursor,
    this.categoryId,
    this.shopId,
    this.search,
    this.sort = 'newest',
  });

  final String? cursor;
  final String? categoryId;
  final String? shopId;
  final String? search;
  final String sort;
}

class AddCartItemInput {
  const AddCartItemInput({required this.productId, this.quantity = 1});

  final String productId;
  final int quantity;
}
