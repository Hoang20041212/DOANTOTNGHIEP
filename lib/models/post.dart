enum PostMediaType { image, video }

class Post {
  const Post({
    required this.id,
    required this.userName,
    required this.userHandle,
    required this.avatarUrl,
    required this.timeAgo,
    required this.content,
    required this.mediaUrl,
    required this.mediaType,
    required this.likeCount,
    required this.commentCount,
    required this.shareCount,
    this.isVerified = false,
    this.authorId = '',
    this.visibility = 'public',
    this.isLiked = false,
    this.isSaved = false,
    this.createdAt,
    this.postType = 'normal',
    this.isReposted = false,
    this.originalAvailable,
    this.originalPost,
    this.mentionUserIds = const {},
  });

  final String id;
  final String userName;
  final String userHandle;
  final String avatarUrl;
  final String timeAgo;
  final String content;
  final String mediaUrl;
  final PostMediaType mediaType;
  final int likeCount;
  final int commentCount;
  final int shareCount;
  final bool isVerified;
  final String authorId;
  final String visibility;
  final bool isLiked;
  final bool isSaved;
  final DateTime? createdAt;
  final String postType;
  final bool isReposted;
  final bool? originalAvailable;
  final Post? originalPost;
  final Map<String, String> mentionUserIds;

  factory Post.fromJson(Map<String, dynamic> json) {
    final author = Map<String, dynamic>.from(
      json['author'] as Map? ?? const {},
    );
    final media = json['media'] is List ? json['media'] as List : const [];
    final firstMedia = media.isEmpty
        ? const <String, dynamic>{}
        : Map<String, dynamic>.from(media.first as Map);
    final createdAt = DateTime.tryParse(json['created_at']?.toString() ?? '');
    return Post(
      id: json['id'].toString(),
      authorId: author['id']?.toString() ?? '',
      userName: author['display_name']?.toString() ?? '',
      userHandle: '@${author['username']?.toString() ?? ''}',
      avatarUrl: author['avatar_url']?.toString() ?? '',
      timeAgo: _relativeTime(createdAt?.toLocal()),
      content: json['content']?.toString() ?? '',
      mediaUrl: firstMedia['type'] == 'video'
          ? firstMedia['thumbnail_url']?.toString() ??
                firstMedia['url']?.toString() ??
                ''
          : firstMedia['url']?.toString() ?? '',
      mediaType: firstMedia['type'] == 'video'
          ? PostMediaType.video
          : PostMediaType.image,
      likeCount: _integer(json['like_count']),
      commentCount: _integer(json['comment_count']),
      shareCount: _integer(json['share_count']),
      isVerified: author['is_verified'] == true,
      visibility: json['visibility']?.toString() ?? 'public',
      isLiked: json['is_liked'] == true,
      isSaved: json['is_saved'] == true,
      createdAt: createdAt?.toLocal(),
      postType: json['post_type']?.toString() ?? 'normal',
      isReposted: json['is_reposted'] == true,
      originalAvailable: json['original_available'] as bool?,
      originalPost: json['original_post'] is Map
          ? Post.fromJson(
              Map<String, dynamic>.from(json['original_post'] as Map),
            )
          : null,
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

  Post copyWith({
    String? content,
    String? visibility,
    int? likeCount,
    int? commentCount,
    bool? isLiked,
    bool? isSaved,
    bool? isReposted,
    int? shareCount,
  }) => Post(
    id: id,
    userName: userName,
    userHandle: userHandle,
    avatarUrl: avatarUrl,
    timeAgo: timeAgo,
    content: content ?? this.content,
    mediaUrl: mediaUrl,
    mediaType: mediaType,
    likeCount: likeCount ?? this.likeCount,
    commentCount: commentCount ?? this.commentCount,
    shareCount: shareCount ?? this.shareCount,
    isVerified: isVerified,
    authorId: authorId,
    visibility: visibility ?? this.visibility,
    isLiked: isLiked ?? this.isLiked,
    isSaved: isSaved ?? this.isSaved,
    createdAt: createdAt,
    postType: postType,
    isReposted: isReposted ?? this.isReposted,
    originalAvailable: originalAvailable,
    originalPost: originalPost,
    mentionUserIds: mentionUserIds,
  );

  static int _integer(Object? value) =>
      value is int ? value : int.tryParse(value?.toString() ?? '') ?? 0;

  static String _relativeTime(DateTime? value) {
    if (value == null) return '';
    final difference = DateTime.now().difference(value);
    if (difference.isNegative || difference.inMinutes < 1) return 'Vừa xong';
    if (difference.inMinutes < 60) return '${difference.inMinutes} phút';
    if (difference.inHours < 24) return '${difference.inHours} giờ';
    if (difference.inDays == 1) return 'Hôm qua';
    if (difference.inDays < 7) return '${difference.inDays} ngày';
    return '${value.day}/${value.month}/${value.year}';
  }
}
