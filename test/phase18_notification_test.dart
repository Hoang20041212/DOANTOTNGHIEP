import 'package:flutter_test/flutter_test.dart';
import 'package:social_commerce_app/core/routing/notification_deep_link.dart';
import 'package:social_commerce_app/models/app_notification.dart';

void main() {
  test('deep-link router maps every important domain centrally', () {
    expect(
      NotificationDeepLinkRouter.resolve(
        type: 'post_like',
        referenceType: 'post',
        referenceId: 'p1',
      ).destination,
      NotificationDestination.post,
    );
    expect(
      NotificationDeepLinkRouter.resolve(
        type: 'payment_success',
        referenceType: 'payment',
        referenceId: 'pay1',
        data: const {'order_id': 'order1'},
      ).targetId,
      'order1',
    );
    expect(
      NotificationDeepLinkRouter.resolve(
        type: 'content_removed',
        referenceType: 'moderation_status',
      ).destination,
      NotificationDestination.accountStatus,
    );
    expect(
      NotificationDeepLinkRouter.resolve(type: 'unknown').destination,
      NotificationDestination.unavailable,
    );
  });

  test('notification parsing carries category, deep link and immutable id', () {
    final item = AppNotification.fromJson({
      'id': 'n1',
      'type': 'post_comment',
      'category': 'comments_replies',
      'title': 'Comment',
      'body': 'Body',
      'is_read': false,
      'deep_link': {
        'route': 'post',
        'target_id': 'p1',
        'fallback': 'Unavailable',
      },
    });
    expect(item.id, 'n1');
    expect(item.category, 'comments_replies');
    expect(item.deepLink['target_id'], 'p1');
    expect(item.markRead().id, item.id);
  });

  test('notification preferences serialize backend category keys', () {
    final preferences = const NotificationPreferences().copyWith(
      messages: false,
      socialInteractions: false,
    );
    expect(preferences.toJson()['messages'], false);
    expect(preferences.toJson()['social_interactions'], false);
    expect(preferences.ordersShopping, true);
  });

  test('activity entries parse post and comment payloads', () {
    final liked = ActivityEntry.fromJson({
      'id': 'liked:p1',
      'type': 'liked',
      'post': {'id': 'p1', 'content': 'A post'},
    });
    final comment = ActivityEntry.fromJson({
      'id': 'c1',
      'type': 'commented',
      'post_id': 'p2',
      'preview': 'My comment',
    });
    expect(liked.postId, 'p1');
    expect(liked.preview, 'A post');
    expect(comment.preview, 'My comment');
  });
}
