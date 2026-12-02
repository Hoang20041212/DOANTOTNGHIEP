import 'chat_message.dart';
import 'chat_user.dart';

class Conversation {
  Conversation({
    required this.id,
    required this.participantId,
    required this.lastMessageText,
    required this.lastMessageAt,
    this.unreadCount = 0,
    this.isTyping = false,
    this.isGroup = false,
    this.members = const [],
    this.lastMessage,
    this.otherLastReadMessageId,
    this.otherLastDeliveredMessageId,
    this.isMuted = false,
    this.name,
    this.description,
    this.avatarUrl,
    this.createdBy,
    this.memberCount = 0,
    this.currentUserRole,
    Map<String, String>? typingUsers,
  }) : typingUsers = typingUsers ?? <String, String>{};

  final String id;
  final String participantId;
  String lastMessageText;
  DateTime lastMessageAt;
  int unreadCount;
  bool isTyping;
  final bool isGroup;
  final List<ChatUser> members;
  ChatMessage? lastMessage;
  String? otherLastReadMessageId;
  String? otherLastDeliveredMessageId;
  bool isMuted;
  final String? name;
  final String? description;
  final String? avatarUrl;
  final String? createdBy;
  final int memberCount;
  final String? currentUserRole;
  final Map<String, String> typingUsers;

  String get displayName =>
      isGroup ? (name?.trim().isNotEmpty == true ? name! : 'Nhóm Lume') : '';
  bool get canManage =>
      isGroup && (currentUserRole == 'owner' || currentUserRole == 'admin');
  bool get isOwner => currentUserRole == 'owner';
  String? get typingLabel {
    final names = typingUsers.values.toList();
    if (names.isEmpty) return null;
    if (names.length == 1) return names.first;
    if (names.length == 2) return '${names.first} và ${names.last}';
    return '${names.length} người';
  }

  factory Conversation.fromJson(
    Map<String, dynamic> json, {
    required String currentUserId,
  }) {
    final members = (json['members'] as List? ?? const [])
        .whereType<Map>()
        .map((item) => ChatUser.fromJson(Map<String, dynamic>.from(item)))
        .toList();
    final other = members.where((item) => item.id != currentUserId).firstOrNull;
    final last = json['last_message'] is Map
        ? ChatMessage.fromJson(
            Map<String, dynamic>.from(json['last_message'] as Map),
          )
        : null;
    final isGroup = json['type'] == 'group';
    final fallback = last?.type == ChatMessageType.image
        ? 'Đã gửi một ảnh'
        : 'Chưa có tin nhắn';
    final preview = last?.text ?? fallback;
    return Conversation(
      id: json['id'].toString(),
      participantId: other?.id ?? '',
      members: members,
      lastMessage: last,
      lastMessageText:
          isGroup &&
              last != null &&
              last.type != ChatMessageType.system &&
              last.senderName?.isNotEmpty == true
          ? '${last.senderName}: $preview'
          : preview,
      lastMessageAt:
          last?.sentAt ??
          DateTime.tryParse(json['updated_at']?.toString() ?? '')?.toLocal() ??
          DateTime.now(),
      unreadCount: int.tryParse(json['unread_count']?.toString() ?? '') ?? 0,
      isGroup: isGroup,
      otherLastReadMessageId: json['other_last_read_message_id']?.toString(),
      otherLastDeliveredMessageId: json['other_last_delivered_message_id']
          ?.toString(),
      isMuted: json['is_muted'] == true,
      name: json['name']?.toString(),
      description: json['description']?.toString(),
      avatarUrl: json['avatar_url']?.toString(),
      createdBy: json['created_by']?.toString(),
      memberCount:
          int.tryParse(json['member_count']?.toString() ?? '') ??
          members.length,
      currentUserRole: json['current_user_role']?.toString(),
    );
  }
}
