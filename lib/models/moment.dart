import 'media_asset.dart';

class Moment {
  const Moment({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userAvatarUrl,
    required this.media,
    required this.createdAt,
    required this.expiresAt,
    required this.viewCount,
    this.caption = '',
    this.visibility = 'public',
  });

  final String id;
  final String userId;
  final String userName;
  final String userAvatarUrl;
  final MediaAsset media;
  final String caption;
  final int viewCount;
  final String visibility;
  final DateTime createdAt;
  final DateTime expiresAt;

  bool get isExpired => !expiresAt.isAfter(DateTime.now());
  Duration get remaining => expiresAt.difference(DateTime.now());

  factory Moment.fromJson(Map<String, dynamic> json) {
    final user = Map<String, dynamic>.from(json['user'] as Map? ?? const {});
    final media = Map<String, dynamic>.from(json['media'] as Map? ?? const {});
    return Moment(
      id: json['id']?.toString() ?? '',
      userId: user['id']?.toString() ?? '',
      userName: user['display_name']?.toString() ?? '',
      userAvatarUrl: user['avatar_url']?.toString() ?? '',
      media: MediaAsset.fromJson(media),
      caption: json['caption']?.toString() ?? '',
      viewCount: int.tryParse(json['view_count']?.toString() ?? '') ?? 0,
      visibility: json['visibility']?.toString() ?? 'public',
      createdAt:
          DateTime.tryParse(json['created_at']?.toString() ?? '')?.toLocal() ??
          DateTime.now(),
      expiresAt:
          DateTime.tryParse(json['expires_at']?.toString() ?? '')?.toLocal() ??
          DateTime.now(),
    );
  }
}
