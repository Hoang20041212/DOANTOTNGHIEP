import 'dart:async';
import 'package:flutter/foundation.dart';
import '../core/repositories/notification_repository.dart';
import '../models/app_notification.dart';
import '../services/chat_realtime_service.dart';

class NotificationController extends ChangeNotifier {
  NotificationController(this._repository, {ChatRealtimeService? realtime})
    : _realtime = realtime;
  final NotificationRepository _repository;
  final ChatRealtimeService? _realtime;
  final List<AppNotification> _items = [];
  StreamSubscription<ChatRealtimeEvent>? _subscription;
  String? _cursor;
  String? _userId;
  bool isLoading = false, isLoadingMore = false, hasMore = false;
  int unreadCount = 0;
  String filter = 'all';
  String? category;
  String? error;
  List<AppNotification> get items => List.unmodifiable(_items);

  Future<void> initialize(String userId) async {
    _userId = userId;
    _subscription ??= _realtime?.events
        .where((event) => event.name == 'notification.created')
        .listen(_onRealtime);
    await _realtime?.subscribeUser(userId);
    await load();
  }

  Future<void> load() async {
    if (isLoading) return;
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      final page = await _repository.getNotifications(
        filter: filter,
        category: category,
      );
      _items
        ..clear()
        ..addAll(page.items);
      _cursor = page.nextCursor;
      hasMore = page.hasMore;
      unreadCount = page.unreadCount;
    } catch (_) {
      error = 'Không thể tải thông báo.';
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadMore() async {
    if (!hasMore || isLoadingMore) return;
    isLoadingMore = true;
    notifyListeners();
    try {
      final page = await _repository.getNotifications(
        cursor: _cursor,
        filter: filter,
        category: category,
      );
      _items.addAll(
        page.items.where((item) => !_items.any((old) => old.id == item.id)),
      );
      _cursor = page.nextCursor;
      hasMore = page.hasMore;
      unreadCount = page.unreadCount;
    } finally {
      isLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> setFilter(String value, {String? notificationCategory}) async {
    if (filter == value && category == notificationCategory) return;
    filter = value;
    category = notificationCategory;
    await load();
  }

  Future<void> markRead(AppNotification item) async {
    if (item.isRead) return;
    final index = _items.indexWhere((value) => value.id == item.id);
    if (index >= 0) _items[index] = item.markRead();
    unreadCount = (unreadCount - 1).clamp(0, 999999);
    notifyListeners();
    try {
      await _repository.markRead(item.id);
    } catch (_) {
      await load();
    }
  }

  Future<void> markAllRead() async {
    if (unreadCount == 0) return;
    final old = List<AppNotification>.from(_items);
    final count = unreadCount;
    for (var i = 0; i < _items.length; i++) {
      _items[i] = _items[i].markRead();
    }
    unreadCount = 0;
    notifyListeners();
    try {
      await _repository.markAllRead();
    } catch (_) {
      _items
        ..clear()
        ..addAll(old);
      unreadCount = count;
      notifyListeners();
    }
  }

  void _onRealtime(ChatRealtimeEvent event) {
    final raw = event.data['notification'];
    if (raw is! Map) return;
    final item = AppNotification.fromJson(Map<String, dynamic>.from(raw));
    _items.removeWhere((old) => old.id == item.id);
    final visible = filter != 'unread' || !item.isRead;
    final categoryMatches = category == null || category == item.category;
    if (visible && categoryMatches) _items.insert(0, item);
    unreadCount =
        int.tryParse(event.data['unread_count']?.toString() ?? '') ??
        unreadCount + 1;
    notifyListeners();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    final userId = _userId;
    if (userId != null) _realtime?.unsubscribeUser(userId);
    _items.clear();
    unreadCount = 0;
    super.dispose();
  }
}
