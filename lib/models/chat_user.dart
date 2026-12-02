/// User summary tailored to chat presentation and presence state.
///
/// This is not a separate domain entity or a future `chat_users` table.
class ChatUser {
  const ChatUser({
    required this.id,
    required this.displayName,
    required this.username,
    this.avatarUrl = '',
    this.isOnline = false,
    this.role = 'member',
    this.lastReadMessageId,
    this.lastActive = 'Không hoạt động gần đây',
  });

  final String id;
  final String displayName;
  final String username;
  final String avatarUrl;
  final bool isOnline;
  final String role;
  final String? lastReadMessageId;
  final String lastActive;

  factory ChatUser.fromJson(Map<String, dynamic> json) {
    final last = DateTime.tryParse(json['last_active_at']?.toString() ?? '');
    final minutes = last == null
        ? null
        : DateTime.now().difference(last.toLocal()).inMinutes;
    return ChatUser(
      id: json['id'].toString(),
      displayName: json['display_name']?.toString() ?? '',
      username: json['username']?.toString() ?? '',
      avatarUrl: json['avatar_url']?.toString() ?? '',
      role: json['role']?.toString() ?? 'member',
      lastReadMessageId: json['last_read_message_id']?.toString(),
      lastActive: minutes == null
          ? 'Không hoạt động gần đây'
          : minutes < 2
          ? 'Vừa hoạt động'
          : minutes < 60
          ? 'Hoạt động $minutes phút trước'
          : 'Hoạt động ${minutes ~/ 60} giờ trước',
    );
  }
}
