/// Canonical identity shared by every Lume feature.
///
/// Authentication, profile, chat, explore, and shop models may expose smaller
/// projections of this entity, but they must keep the same [id]. Credentials
/// are deliberately not part of the client-side user entity.
class User {
  const User({
    required this.id,
    required this.username,
    required this.email,
    required this.displayName,
    required this.avatarUrl,
    required this.bio,
    required this.coverUrl,
    required this.location,
    required this.website,
    required this.isVerified,
    required this.accountStatus,
    required this.createdAt,
    required this.updatedAt,
    this.followersCount = 0,
    this.followingCount = 0,
    this.postCount = 0,
    this.isFollowing = false,
  });

  final String id;
  final String username;
  final String email;
  final String displayName;
  final String avatarUrl;
  final String bio;
  final String coverUrl;
  final String location;
  final String website;
  final bool isVerified;
  final String accountStatus;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int followersCount;
  final int followingCount;
  final int postCount;
  final bool isFollowing;

  factory User.fromJson(Map<String, dynamic> json) {
    final createdAt = DateTime.tryParse(json['created_at']?.toString() ?? '');
    final updatedAt = DateTime.tryParse(json['updated_at']?.toString() ?? '');
    return User(
      id: json['id'].toString(),
      username: json['username']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      displayName: json['display_name']?.toString() ?? '',
      avatarUrl: json['avatar_url']?.toString() ?? '',
      bio: json['bio']?.toString() ?? '',
      coverUrl: json['cover_url']?.toString() ?? '',
      location: json['location']?.toString() ?? '',
      website: json['website']?.toString() ?? '',
      isVerified: json['is_verified'] == true,
      accountStatus: json['account_status']?.toString() ?? 'active',
      createdAt: createdAt?.toLocal() ?? DateTime.now(),
      updatedAt: updatedAt?.toLocal() ?? createdAt?.toLocal() ?? DateTime.now(),
      followersCount: _integer(json['follower_count']),
      followingCount: _integer(json['following_count']),
      postCount: _integer(json['post_count']),
      isFollowing: json['is_following'] == true,
    );
  }

  static int _integer(Object? value) =>
      value is int ? value : int.tryParse(value?.toString() ?? '') ?? 0;
}
