class Story {
  const Story({
    required this.name,
    required this.avatarUrl,
    this.isViewed = false,
  });

  final String name;
  final String avatarUrl;
  final bool isViewed;
}
