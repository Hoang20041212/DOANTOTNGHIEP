import 'post.dart';

class ProfileMedia {
  const ProfileMedia({
    required this.id,
    required this.url,
    required this.likeCount,
    required this.viewCount,
    this.isVideo = false,
  });

  final String id;
  final String url;
  final int likeCount;
  final int viewCount;
  final bool isVideo;
}

/// Detailed User projection plus relation-derived and UI-only profile data.
///
/// This is a profile view model, not an independent user identity. Its [id]
/// always refers to the canonical User id.
class UserProfile {
  const UserProfile({
    required this.id,
    required this.displayName,
    required this.username,
    required this.avatarUrl,
    required this.coverUrl,
    required this.bio,
    required this.location,
    required this.website,
    required this.followersCount,
    required this.followingCount,
    required this.posts,
    required this.media,
    required this.productIds,
    this.isVerified = false,
    this.isFollowing = false,
    this.isCurrentUser = false,
    this.joinedAt = 'Tháng 4, 2024',
    this.creatorCategory = 'Nhà sáng tạo nội dung',
    this.totalLikes = 0,
    this.shopRating = 0,
    this.serverPostCount,
  });

  final String id;
  final String displayName;
  final String username;
  final String avatarUrl;
  final String coverUrl;
  final String bio;
  final String location;
  final String website;
  final bool isVerified;
  final bool isFollowing;
  final bool isCurrentUser;
  final int followersCount;
  final int followingCount;
  final List<Post> posts;
  final List<ProfileMedia> media;
  final List<String> productIds;
  final String joinedAt;
  final String creatorCategory;
  final int totalLikes;
  final double shopRating;
  final int? serverPostCount;

  int get postCount => serverPostCount ?? posts.length;
  bool get hasShop => productIds.isNotEmpty;

  UserProfile copyWith({
    String? displayName,
    String? username,
    String? avatarUrl,
    String? coverUrl,
    String? bio,
    String? location,
    String? website,
    bool? isFollowing,
    int? followersCount,
    int? followingCount,
    int? serverPostCount,
    List<Post>? posts,
  }) {
    return UserProfile(
      id: id,
      displayName: displayName ?? this.displayName,
      username: username ?? this.username,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      coverUrl: coverUrl ?? this.coverUrl,
      bio: bio ?? this.bio,
      location: location ?? this.location,
      website: website ?? this.website,
      isVerified: isVerified,
      isFollowing: isFollowing ?? this.isFollowing,
      isCurrentUser: isCurrentUser,
      followersCount: followersCount ?? this.followersCount,
      followingCount: followingCount ?? this.followingCount,
      posts: posts ?? this.posts,
      media: media,
      productIds: productIds,
      joinedAt: joinedAt,
      creatorCategory: creatorCategory,
      totalLikes: totalLikes,
      shopRating: shopRating,
      serverPostCount: serverPostCount ?? this.serverPostCount,
    );
  }
}
