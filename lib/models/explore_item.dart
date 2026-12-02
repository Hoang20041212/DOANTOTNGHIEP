enum ExploreItemType { image, video, story, shop }

class ExploreItem {
  const ExploreItem({
    required this.id,
    required this.creatorId,
    required this.title,
    required this.caption,
    required this.creatorName,
    required this.creatorHandle,
    required this.creatorAvatarUrl,
    required this.mediaUrl,
    required this.type,
    required this.category,
    required this.metricLabel,
    this.isTrending = false,
    this.price,
    this.isLiked = false,
    this.isSaved = false,
    this.isFavorite = false,
  });

  final String id;

  /// Canonical backend `User.id` for the displayed creator.
  final String creatorId;
  final String title;
  final String caption;
  final String creatorName;
  final String creatorHandle;
  final String creatorAvatarUrl;
  final String mediaUrl;
  final ExploreItemType type;
  final String category;
  final String metricLabel;
  final bool isTrending;
  final String? price;
  final bool isLiked;
  final bool isSaved;
  final bool isFavorite;

  factory ExploreItem.fromJson(Map<String, dynamic> json) {
    final creator = Map<String, dynamic>.from(
      json['creator'] as Map? ?? const {},
    );
    final media = Map<String, dynamic>.from(json['media'] as Map? ?? const {});
    final product = Map<String, dynamic>.from(
      json['product'] as Map? ?? const {},
    );
    final engagement = Map<String, dynamic>.from(
      json['engagement'] as Map? ?? const {},
    );
    final rawType = json['type']?.toString();
    final type = rawType == 'product'
        ? ExploreItemType.shop
        : rawType == 'video'
        ? ExploreItemType.video
        : ExploreItemType.image;
    return ExploreItem(
      id: json['id'].toString(),
      creatorId: creator['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      caption: json['caption']?.toString() ?? '',
      creatorName: creator['display_name']?.toString() ?? '',
      creatorHandle: '@${creator['username']?.toString() ?? ''}',
      creatorAvatarUrl: creator['avatar_url']?.toString() ?? '',
      mediaUrl:
          media['thumbnail_url']?.toString() ?? media['url']?.toString() ?? '',
      type: type,
      category: rawType ?? 'post',
      metricLabel: type == ExploreItemType.shop
          ? '${engagement['sold_count'] ?? 0} đã bán'
          : '${engagement['like_count'] ?? 0} lượt thích',
      isTrending: false,
      price: product['price'] == null ? null : '${product['price']} ₫',
      isLiked: engagement['is_liked'] == true,
      isSaved: engagement['is_saved'] == true,
      isFavorite: engagement['is_favorite'] == true,
    );
  }

  ExploreItem copyWith({bool? isLiked, bool? isSaved, bool? isFavorite}) =>
      ExploreItem(
        id: id,
        creatorId: creatorId,
        title: title,
        caption: caption,
        creatorName: creatorName,
        creatorHandle: creatorHandle,
        creatorAvatarUrl: creatorAvatarUrl,
        mediaUrl: mediaUrl,
        type: type,
        category: category,
        metricLabel: metricLabel,
        isTrending: isTrending,
        price: price,
        isLiked: isLiked ?? this.isLiked,
        isSaved: isSaved ?? this.isSaved,
        isFavorite: isFavorite ?? this.isFavorite,
      );

  factory ExploreItem.fromPostJson(Map<String, dynamic> json) {
    final author = Map<String, dynamic>.from(
      json['author'] as Map? ?? const {},
    );
    final mediaList = json['media'] as List? ?? const [];
    final media = mediaList.isEmpty
        ? const <String, dynamic>{}
        : Map<String, dynamic>.from(mediaList.first as Map);
    return ExploreItem.fromJson({
      'id': json['id'],
      'type': media['type'] == 'video' ? 'video' : 'post',
      'title': json['content'],
      'caption': json['content'],
      'creator': author,
      'media': media,
      'engagement': {
        'like_count': json['like_count'],
        'comment_count': json['comment_count'],
        'is_liked': json['is_liked'],
        'is_saved': json['is_saved'],
      },
    });
  }

  factory ExploreItem.fromProductJson(Map<String, dynamic> json) {
    final shop = Map<String, dynamic>.from(json['shop'] as Map? ?? const {});
    final owner = Map<String, dynamic>.from(shop['owner'] as Map? ?? const {});
    return ExploreItem.fromJson({
      'id': json['id'],
      'type': 'product',
      'title': json['name'],
      'caption': json['description'],
      'creator': owner,
      'media': {'url': json['thumbnail'], 'thumbnail_url': json['thumbnail']},
      'engagement': {
        'sold_count': json['sold_count'],
        'rating': json['rating'],
        'is_favorite': json['is_favorite'],
      },
      'product': json,
    });
  }

  bool matches(String keyword) {
    final normalized = keyword.trim().toLowerCase();
    if (normalized.isEmpty) return true;
    return '$title $caption $creatorName $creatorHandle $category'
        .toLowerCase()
        .contains(normalized);
  }
}
