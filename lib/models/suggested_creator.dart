/// Explore-specific user summary returned as a suggestion DTO.
///
/// This is not a separate domain entity or database table.
class SuggestedCreator {
  const SuggestedCreator({
    required this.id,
    required this.userId,
    required this.name,
    required this.handle,
    required this.bio,
    required this.avatarUrl,
    this.isVerified = false,
  });

  final String id;

  /// Canonical backend `User.id`; [id] only identifies the suggestion card.
  final String userId;
  final String name;
  final String handle;
  final String bio;
  final String avatarUrl;
  final bool isVerified;

  factory SuggestedCreator.fromJson(Map<String, dynamic> json) =>
      SuggestedCreator(
        id: json['id'].toString(),
        userId: json['id'].toString(),
        name: json['display_name']?.toString() ?? '',
        handle: '@${json['username']?.toString() ?? ''}',
        bio: json['bio']?.toString() ?? '',
        avatarUrl: json['avatar_url']?.toString() ?? '',
        isVerified: json['is_verified'] == true,
      );
}
