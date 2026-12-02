enum ChatMessageType { text, image, post, system }

enum MessageStatus { sending, sent, delivered, seen, failed }

class ChatMessage {
  ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.type,
    required this.sentAt,
    this.text,
    this.senderName,
    this.imageUrl,
    this.replyToMessageId,
    this.replyTo,
    this.moment,
    this.sharedPost,
    this.status = MessageStatus.delivered,
    this.isDeleted = false,
    Set<String>? reactions,
  }) : reactions = reactions ?? {};

  final String id;
  final String conversationId;
  final String senderId;
  final ChatMessageType type;
  final String? text;
  final String? senderName;
  final String? imageUrl;
  final DateTime sentAt;
  final String? replyToMessageId;
  final ChatMessage? replyTo;
  final ChatMomentReference? moment;
  final ChatPostReference? sharedPost;
  final MessageStatus status;
  final bool isDeleted;
  final Set<String> reactions;

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final sender = Map<String, dynamic>.from(
      json['sender'] as Map? ?? const {},
    );
    final media = Map<String, dynamic>.from(json['media'] as Map? ?? const {});
    final reply = json['reply_to'] is Map
        ? Map<String, dynamic>.from(json['reply_to'] as Map)
        : null;
    final conversationId = json['conversation_id']?.toString() ?? '';
    final momentJson = json['moment'] is Map
        ? Map<String, dynamic>.from(json['moment'] as Map)
        : null;
    return ChatMessage(
      id: json['id'].toString(),
      conversationId: conversationId,
      senderId: sender['id']?.toString() ?? '',
      senderName: sender['display_name']?.toString(),
      type: switch (json['type']) {
        'image' => ChatMessageType.image,
        'post' => ChatMessageType.post,
        'system' => ChatMessageType.system,
        _ => ChatMessageType.text,
      },
      text: json['is_deleted'] == true
          ? 'Tin nhắn đã bị xóa'
          : json['content']?.toString(),
      imageUrl: media['url']?.toString(),
      sentAt:
          DateTime.tryParse(json['created_at']?.toString() ?? '')?.toLocal() ??
          DateTime.now(),
      status: _status(json['delivery_status']?.toString()),
      replyToMessageId: reply?['id']?.toString(),
      replyTo: reply == null
          ? null
          : ChatMessage(
              id: reply['id'].toString(),
              conversationId: conversationId,
              senderId: (reply['sender'] as Map?)?['id']?.toString() ?? '',
              senderName: (reply['sender'] as Map?)?['display_name']
                  ?.toString(),
              type: reply['type'] == 'image'
                  ? ChatMessageType.image
                  : ChatMessageType.text,
              text: reply['is_deleted'] == true
                  ? 'Tin nhắn đã bị xóa'
                  : reply['content']?.toString(),
              sentAt: DateTime.fromMillisecondsSinceEpoch(0),
              isDeleted: reply['is_deleted'] == true,
            ),
      moment: momentJson == null
          ? null
          : ChatMomentReference.fromJson(momentJson),
      sharedPost: json['type'] == 'post'
          ? ChatPostReference.fromMessageJson(json)
          : null,
      isDeleted: json['is_deleted'] == true,
      reactions: (json['reactions'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => _emoji(item['reaction']?.toString() ?? ''))
          .where((item) => item.isNotEmpty)
          .toSet(),
    );
  }

  static String _emoji(String key) =>
      const {'heart': '❤️', 'like': '👍', 'laugh': '😂', 'wow': '😮'}[key] ??
      '';
  static String reactionKey(String emoji) =>
      const {'❤️': 'heart', '👍': 'like', '😂': 'laugh', '😮': 'wow'}[emoji] ??
      emoji;

  static MessageStatus _status(String? value) => switch (value) {
    'seen' => MessageStatus.seen,
    'delivered' => MessageStatus.delivered,
    _ => MessageStatus.sent,
  };
}

class ChatPostReference {
  const ChatPostReference({
    required this.available,
    this.id,
    this.authorName,
    this.caption,
    this.thumbnailUrl,
  });
  final bool available;
  final String? id;
  final String? authorName;
  final String? caption;
  final String? thumbnailUrl;

  factory ChatPostReference.fromMessageJson(Map<String, dynamic> json) {
    final data = json['shared_post'] is Map
        ? Map<String, dynamic>.from(json['shared_post'] as Map)
        : null;
    if (data == null) {
      return ChatPostReference(
        available: json['shared_post_available'] == true,
      );
    }
    final author = Map<String, dynamic>.from(
      data['author'] as Map? ?? const {},
    );
    final media = data['media'] is List ? data['media'] as List : const [];
    final first = media.isNotEmpty && media.first is Map
        ? Map<String, dynamic>.from(media.first as Map)
        : const <String, dynamic>{};
    return ChatPostReference(
      available: true,
      id: data['id']?.toString(),
      authorName: author['display_name']?.toString(),
      caption: data['content']?.toString(),
      thumbnailUrl:
          first['thumbnail_url']?.toString() ?? first['url']?.toString(),
    );
  }
}

class ChatMomentReference {
  const ChatMomentReference({
    required this.id,
    required this.ownerId,
    required this.isExpired,
    this.caption,
    this.mediaUrl,
  });
  final String id;
  final String ownerId;
  final bool isExpired;
  final String? caption;
  final String? mediaUrl;

  factory ChatMomentReference.fromJson(Map<String, dynamic> json) {
    final media = json['media'] is Map
        ? Map<String, dynamic>.from(json['media'] as Map)
        : null;
    return ChatMomentReference(
      id: json['id']?.toString() ?? '',
      ownerId: json['owner_id']?.toString() ?? '',
      isExpired: json['is_expired'] == true,
      caption: json['caption']?.toString(),
      mediaUrl:
          media?['thumbnail_url']?.toString() ?? media?['url']?.toString(),
    );
  }
}
