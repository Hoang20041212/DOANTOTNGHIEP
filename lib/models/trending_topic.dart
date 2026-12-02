class TrendingTopic {
  const TrendingTopic({
    required this.name,
    required this.postCount,
    required this.category,
  });

  final String name;
  final String postCount;
  final String category;

  factory TrendingTopic.fromJson(Map<String, dynamic> json) => TrendingTopic(
    name: json['title']?.toString() ?? '',
    postCount: '${json['post_count'] ?? 0} bài viết',
    category: json['slug']?.toString() ?? 'for_you',
  );
}
