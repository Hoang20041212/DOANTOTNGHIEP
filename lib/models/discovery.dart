import 'post.dart';

class SearchHashtag {
  const SearchHashtag({
    required this.id,
    required this.name,
    required this.normalizedName,
    required this.postCount,
  });
  final String id;
  final String name;
  final String normalizedName;
  final int postCount;

  factory SearchHashtag.fromJson(Map<String, dynamic> json) => SearchHashtag(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    normalizedName: json['normalized_name']?.toString() ?? '',
    postCount: int.tryParse(json['post_count']?.toString() ?? '') ?? 0,
  );
}

class SearchShop {
  const SearchShop({
    required this.id,
    required this.name,
    required this.slug,
    required this.logoUrl,
    required this.ownerName,
    required this.rating,
    required this.productCount,
    required this.isVerified,
  });
  final String id;
  final String name;
  final String slug;
  final String logoUrl;
  final String ownerName;
  final double rating;
  final int productCount;
  final bool isVerified;

  factory SearchShop.fromJson(Map<String, dynamic> json) {
    final owner = Map<String, dynamic>.from(json['owner'] as Map? ?? const {});
    return SearchShop(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      logoUrl: json['logo_url']?.toString() ?? '',
      ownerName: owner['display_name']?.toString() ?? '',
      rating: double.tryParse(json['rating']?.toString() ?? '') ?? 0,
      productCount: int.tryParse(json['product_count']?.toString() ?? '') ?? 0,
      isVerified: owner['is_verified'] == true,
    );
  }
}

class SearchHistoryEntry {
  const SearchHistoryEntry({
    required this.id,
    required this.query,
    required this.searchType,
    this.lastSearchedAt,
  });
  final String id;
  final String query;
  final String searchType;
  final DateTime? lastSearchedAt;

  factory SearchHistoryEntry.fromJson(Map<String, dynamic> json) =>
      SearchHistoryEntry(
        id: json['id']?.toString() ?? '',
        query: json['query']?.toString() ?? '',
        searchType: json['search_type']?.toString() ?? 'all',
        lastSearchedAt: DateTime.tryParse(
          json['last_searched_at']?.toString() ?? '',
        ),
      );
}

class HashtagPage {
  const HashtagPage({
    required this.hashtag,
    required this.posts,
    required this.hasMore,
    this.nextCursor,
  });
  final SearchHashtag hashtag;
  final List<Post> posts;
  final bool hasMore;
  final String? nextCursor;
}
