import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:social_commerce_app/core/repositories/notification_repository.dart';
import 'package:social_commerce_app/data/notification_controller.dart';
import 'package:social_commerce_app/models/app_notification.dart';
import 'package:social_commerce_app/screens/notifications/notification_center_screen.dart';

void main() {
  testWidgets('loads notifications, marks one and marks all read', (
    tester,
  ) async {
    final repository = _FakeNotificationRepository();
    final controller = NotificationController(repository);
    await controller.load();
    AppNotification? opened;
    await tester.pumpWidget(
      MaterialApp(
        home: NotificationCenterScreen(
          controller: controller,
          onOpen: (item) => opened = item,
        ),
      ),
    );
    expect(find.text('An đã thích bài viết của bạn'), findsOneWidget);
    expect(controller.unreadCount, 2);
    await tester.tap(find.byKey(const ValueKey('notification-n1')));
    await tester.pump();
    expect(opened?.referenceType, 'post');
    expect(controller.unreadCount, 1);
    await tester.tap(find.text('Đánh dấu tất cả đã đọc'));
    await tester.pump();
    expect(repository.markAllCalls, 1);
    expect(controller.unreadCount, 0);
    controller.dispose();
  });

  testWidgets('shows empty and retries errors', (tester) async {
    final repository = _FakeNotificationRepository()..fail = true;
    final controller = NotificationController(repository);
    await controller.load();
    await tester.pumpWidget(
      MaterialApp(
        home: NotificationCenterScreen(controller: controller, onOpen: (_) {}),
      ),
    );
    expect(find.text('Không thể tải thông báo.'), findsOneWidget);
    repository.fail = false;
    repository.values.clear();
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('Bạn chưa có thông báo nào'), findsOneWidget);
    controller.dispose();
  });
}

class _FakeNotificationRepository implements NotificationRepository {
  bool fail = false;
  int markAllCalls = 0;
  final values = <AppNotification>[
    const AppNotification(
      id: 'n1',
      type: 'post_like',
      title: 'Like',
      body: 'An đã thích bài viết của bạn',
      isRead: false,
      referenceType: 'post',
      referenceId: 'p1',
    ),
    const AppNotification(
      id: 'n2',
      type: 'follow',
      title: 'Follow',
      body: 'Bình đã theo dõi bạn',
      isRead: false,
      referenceType: 'user',
      referenceId: 'u2',
    ),
  ];
  @override
  Future<NotificationPage> getNotifications({
    String? cursor,
    String filter = 'all',
    String? category,
  }) async {
    if (fail) throw Exception('offline');
    return NotificationPage(
      items: List.of(values),
      hasMore: false,
      unreadCount: values.where((item) => !item.isRead).length,
    );
  }

  @override
  Future<AppNotification> markRead(String id) async =>
      values.firstWhere((item) => item.id == id).markRead();
  @override
  Future<AppNotification> markUnread(String id) async =>
      values.firstWhere((item) => item.id == id);
  @override
  Future<void> markAllRead() async {
    markAllCalls++;
  }

  @override
  Future<int> unreadCount() async =>
      values.where((item) => !item.isRead).length;
  @override
  Future<NotificationPreferences> getPreferences() async =>
      const NotificationPreferences();
  @override
  Future<NotificationPreferences> updatePreferences(
    NotificationPreferences preferences,
  ) async => preferences;
  @override
  Future<List<ActivityEntry>> getActivity(String kind, {int page = 1}) async =>
      const [];
  @override
  Future<String> registerDevice({
    required String token,
    required String platform,
    String? deviceName,
  }) async => 'device';
  @override
  Future<void> removeDevice(String idOrToken) async {}
}
