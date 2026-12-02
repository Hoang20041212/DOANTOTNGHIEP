import '../../models/app_notification.dart';

abstract interface class NotificationRepository {
  Future<NotificationPage> getNotifications({
    String? cursor,
    String filter = 'all',
    String? category,
  });
  Future<AppNotification> markRead(String id);
  Future<void> markAllRead();
  Future<int> unreadCount();
  Future<AppNotification> markUnread(String id);
  Future<NotificationPreferences> getPreferences();
  Future<NotificationPreferences> updatePreferences(
    NotificationPreferences preferences,
  );
  Future<List<ActivityEntry>> getActivity(String kind, {int page = 1});
  Future<String> registerDevice({
    required String token,
    required String platform,
    String? deviceName,
  });
  Future<void> removeDevice(String idOrToken);
}
