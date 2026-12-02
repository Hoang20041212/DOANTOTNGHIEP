class NotificationActor {
  const NotificationActor({
    required this.id,
    required this.displayName,
    this.avatarUrl,
  });
  final String id, displayName;
  final String? avatarUrl;
  factory NotificationActor.fromJson(Map<String, dynamic> json) =>
      NotificationActor(
        id: json['id'].toString(),
        displayName: json['display_name']?.toString() ?? '',
        avatarUrl: json['avatar_url']?.toString(),
      );
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.isRead,
    this.actor,
    this.referenceType,
    this.referenceId,
    this.createdAt,
    this.readAt,
    this.data = const {},
    this.category = 'mandatory_system',
    this.deepLink = const {},
  });
  final String id, type, title, body;
  final NotificationActor? actor;
  final String? referenceType, referenceId;
  final bool isRead;
  final DateTime? createdAt, readAt;
  final Map<String, dynamic> data;
  final String category;
  final Map<String, dynamic> deepLink;

  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      AppNotification(
        id: json['id'].toString(),
        type: json['type'].toString(),
        category: json['category']?.toString() ?? 'mandatory_system',
        title: json['title'].toString(),
        body: json['body'].toString(),
        actor: json['actor'] is Map
            ? NotificationActor.fromJson(
                Map<String, dynamic>.from(json['actor'] as Map),
              )
            : null,
        referenceType: json['reference_type']?.toString(),
        referenceId: json['reference_id']?.toString(),
        isRead: json['is_read'] == true,
        createdAt: DateTime.tryParse(
          json['created_at']?.toString() ?? '',
        )?.toLocal(),
        readAt: DateTime.tryParse(json['read_at']?.toString() ?? '')?.toLocal(),
        data: Map<String, dynamic>.from(json['data'] as Map? ?? const {}),
        deepLink: Map<String, dynamic>.from(
          json['deep_link'] as Map? ?? const {},
        ),
      );

  AppNotification markRead() => AppNotification(
    id: id,
    type: type,
    title: title,
    body: body,
    isRead: true,
    actor: actor,
    referenceType: referenceType,
    referenceId: referenceId,
    createdAt: createdAt,
    readAt: DateTime.now(),
    data: data,
    category: category,
    deepLink: deepLink,
  );
}

class NotificationPreferences {
  const NotificationPreferences({
    this.socialInteractions = true,
    this.followers = true,
    this.commentsReplies = true,
    this.messages = true,
    this.moments = true,
    this.ordersShopping = true,
    this.pushEnabled = true,
  });
  final bool socialInteractions, followers, commentsReplies, messages;
  final bool moments, ordersShopping, pushEnabled;

  factory NotificationPreferences.fromJson(Map<String, dynamic> json) =>
      NotificationPreferences(
        socialInteractions: json['social_interactions'] != false,
        followers: json['followers'] != false,
        commentsReplies: json['comments_replies'] != false,
        messages: json['messages'] != false,
        moments: json['moments'] != false,
        ordersShopping: json['orders_shopping'] != false,
        pushEnabled: json['push_enabled'] != false,
      );

  Map<String, dynamic> toJson() => {
    'social_interactions': socialInteractions,
    'followers': followers,
    'comments_replies': commentsReplies,
    'messages': messages,
    'moments': moments,
    'orders_shopping': ordersShopping,
    'push_enabled': pushEnabled,
  };

  NotificationPreferences copyWith({
    bool? socialInteractions,
    bool? followers,
    bool? commentsReplies,
    bool? messages,
    bool? moments,
    bool? ordersShopping,
    bool? pushEnabled,
  }) => NotificationPreferences(
    socialInteractions: socialInteractions ?? this.socialInteractions,
    followers: followers ?? this.followers,
    commentsReplies: commentsReplies ?? this.commentsReplies,
    messages: messages ?? this.messages,
    moments: moments ?? this.moments,
    ordersShopping: ordersShopping ?? this.ordersShopping,
    pushEnabled: pushEnabled ?? this.pushEnabled,
  );
}

class ActivityEntry {
  const ActivityEntry({
    required this.id,
    required this.type,
    this.postId,
    this.preview,
    this.createdAt,
  });
  final String id, type;
  final String? postId, preview;
  final DateTime? createdAt;

  factory ActivityEntry.fromJson(Map<String, dynamic> json) {
    final post = json['post'] is Map
        ? Map<String, dynamic>.from(json['post'] as Map)
        : const <String, dynamic>{};
    return ActivityEntry(
      id: json['id'].toString(),
      type: json['type']?.toString() ?? '',
      postId: json['post_id']?.toString() ?? post['id']?.toString(),
      preview: json['preview']?.toString() ?? post['content']?.toString() ?? '',
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
    );
  }
}

class NotificationPage {
  const NotificationPage({
    required this.items,
    required this.hasMore,
    required this.unreadCount,
    this.nextCursor,
  });
  final List<AppNotification> items;
  final String? nextCursor;
  final bool hasMore;
  final int unreadCount;
}
