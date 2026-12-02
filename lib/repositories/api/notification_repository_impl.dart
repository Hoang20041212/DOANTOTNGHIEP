import '../../core/api/api_client.dart';
import '../../core/repositories/notification_repository.dart';
import '../../models/app_notification.dart';

Map<String, dynamic> _map(Object? value) =>
    Map<String, dynamic>.from(value as Map);

class NotificationRepositoryImpl implements NotificationRepository {
  NotificationRepositoryImpl(this._client);
  final ApiClient _client;

  @override
  Future<NotificationPage> getNotifications({
    String? cursor,
    String filter = 'all',
    String? category,
  }) async {
    final response = await _client.get<List<AppNotification>>(
      '/notifications',
      query: {'cursor': ?cursor, 'filter': filter, 'category': ?category},
      decoder: (json) => (json as List)
          .map((item) => AppNotification.fromJson(_map(item)))
          .toList(),
    );
    return NotificationPage(
      items: response.data,
      nextCursor: response.meta?.nextCursor,
      hasMore: response.meta?.hasMore ?? false,
      unreadCount: response.meta?.unreadCount ?? 0,
    );
  }

  @override
  Future<AppNotification> markRead(String id) async =>
      (await _client.patch<AppNotification>(
        '/notifications/$id/read',
        data: const {},
        decoder: (json) => AppNotification.fromJson(_map(json)),
      )).data;
  @override
  Future<void> markAllRead() async {
    await _client.post<Map<String, dynamic>>(
      '/notifications/read-all',
      data: const {},
      decoder: _map,
    );
  }

  @override
  Future<AppNotification> markUnread(String id) async =>
      (await _client.patch<AppNotification>(
        '/notifications/$id/unread',
        data: const {},
        decoder: (json) => AppNotification.fromJson(_map(json)),
      )).data;

  @override
  Future<NotificationPreferences> getPreferences() async =>
      (await _client.get<NotificationPreferences>(
        '/notification-preferences',
        decoder: (json) => NotificationPreferences.fromJson(_map(json)),
      )).data;

  @override
  Future<NotificationPreferences> updatePreferences(
    NotificationPreferences preferences,
  ) async => (await _client.patch<NotificationPreferences>(
    '/notification-preferences',
    data: preferences.toJson(),
    decoder: (json) => NotificationPreferences.fromJson(_map(json)),
  )).data;

  @override
  Future<List<ActivityEntry>> getActivity(String kind, {int page = 1}) async =>
      (await _client.get<List<ActivityEntry>>(
        '/activity/$kind',
        query: {'page': page},
        decoder: (json) => (json as List)
            .map((item) => ActivityEntry.fromJson(_map(item)))
            .toList(),
      )).data;

  @override
  Future<int> unreadCount() async =>
      (await _client.get<Map<String, dynamic>>(
            '/notifications/unread-count',
            decoder: _map,
          )).data['unread_count']
          as int? ??
      0;
  @override
  Future<String> registerDevice({
    required String token,
    required String platform,
    String? deviceName,
  }) async => (await _client.post<Map<String, dynamic>>(
    '/devices',
    data: {'token': token, 'platform': platform, 'device_name': ?deviceName},
    decoder: _map,
  )).data['id'].toString();
  @override
  Future<void> removeDevice(String idOrToken) =>
      _client.delete('/devices/${Uri.encodeComponent(idOrToken)}');
}
