/// Pagination metadata shared by every paginated API response.
///
/// Cursor fields are used by feeds, comments, messages, and Explore. Page
/// fields are reserved for stable, back-office style lists such as orders.
class PaginationMeta {
  const PaginationMeta({
    this.nextCursor,
    required this.hasMore,
    this.currentPage,
    this.lastPage,
    this.perPage,
    this.total,
    this.unreadCount,
  });

  factory PaginationMeta.fromJson(Map<String, dynamic> json) {
    int? integer(String key) {
      final value = json[key];
      if (value is int) return value;
      return int.tryParse(value?.toString() ?? '');
    }

    return PaginationMeta(
      nextCursor: json['next_cursor'] as String?,
      hasMore: json['has_more'] == true,
      currentPage: integer('current_page'),
      lastPage: integer('last_page'),
      perPage: integer('per_page'),
      total: integer('total'),
      unreadCount: integer('unread_count'),
    );
  }

  final String? nextCursor;
  final bool hasMore;
  final int? currentPage;
  final int? lastPage;
  final int? perPage;
  final int? total;
  final int? unreadCount;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'next_cursor': nextCursor,
    'has_more': hasMore,
    if (currentPage != null) 'current_page': currentPage,
    if (lastPage != null) 'last_page': lastPage,
    if (perPage != null) 'per_page': perPage,
    if (total != null) 'total': total,
    if (unreadCount != null) 'unread_count': unreadCount,
  };
}
