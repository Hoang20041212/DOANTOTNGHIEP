import 'package:flutter/material.dart';
import '../../data/notification_controller.dart';
import '../../models/app_notification.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/user_avatar.dart';

class NotificationCenterScreen extends StatelessWidget {
  const NotificationCenterScreen({
    super.key,
    required this.controller,
    required this.onOpen,
  });
  final NotificationController controller;
  final ValueChanged<AppNotification> onOpen;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => Scaffold(
      key: const ValueKey('notification-center'),
      appBar: AppBar(
        title: const Text('Thông báo'),
        actions: [
          TextButton(
            onPressed: controller.unreadCount == 0
                ? null
                : controller.markAllRead,
            child: const Text('Đánh dấu tất cả đã đọc'),
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: _body(context),
      bottomNavigationBar: SafeArea(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('Tất cả'),
                selected:
                    controller.filter == 'all' && controller.category == null,
                onSelected: (_) => controller.setFilter('all'),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Chưa đọc'),
                selected: controller.filter == 'unread',
                onSelected: (_) => controller.setFilter('unread'),
              ),
              for (final entry in const {
                'social_interactions': 'Tương tác',
                'messages': 'Tin nhắn',
                'orders_shopping': 'Mua sắm',
                'mandatory_system': 'Hệ thống',
              }.entries) ...[
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(entry.value),
                  selected: controller.category == entry.key,
                  onSelected: (_) => controller.setFilter(
                    'all',
                    notificationCategory: entry.key,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );

  Widget _body(BuildContext context) {
    if (controller.isLoading && controller.items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (controller.error != null && controller.items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(controller.error!),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: controller.load,
              child: const Text('Thử lại'),
            ),
          ],
        ),
      );
    }
    if (controller.items.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.notifications_none_rounded, size: 48),
            SizedBox(height: 12),
            Text('Bạn chưa có thông báo nào'),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: controller.load,
      child: NotificationListener<ScrollNotification>(
        onNotification: (event) {
          if (event.metrics.extentAfter < 300) {
            controller.loadMore();
          }
          return false;
        },
        child: ListView.separated(
          itemCount:
              controller.items.length + (controller.isLoadingMore ? 1 : 0),
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, index) {
            if (index == controller.items.length) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final item = controller.items[index];
            return Material(
              color: item.isRead
                  ? Colors.transparent
                  : Theme.of(
                      context,
                    ).colorScheme.primaryContainer.withValues(alpha: .22),
              child: ListTile(
                key: ValueKey('notification-${item.id}'),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                leading: item.actor != null
                    ? UserAvatar(imageUrl: item.actor!.avatarUrl ?? '')
                    : CircleAvatar(child: Icon(_icon(item.type))),
                title: Text(
                  item.body,
                  style: TextStyle(
                    fontWeight: item.isRead
                        ? FontWeight.normal
                        : FontWeight.w700,
                  ),
                ),
                subtitle: Text(_relative(item.createdAt)),
                trailing: item.isRead
                    ? null
                    : Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                onTap: () async {
                  await controller.markRead(item);
                  onOpen(item);
                },
              ),
            );
          },
        ),
      ),
    );
  }

  IconData _icon(String type) => switch (type) {
    'order_created' ||
    'order_status' ||
    'new_order' => Icons.local_shipping_outlined,
    'payment_success' ||
    'payment_failed' ||
    'payment_expired' => Icons.payments_outlined,
    'message' || 'group_message' => Icons.chat_bubble_outline,
    'post_like' => Icons.favorite_outline,
    'post_comment' || 'comment_reply' => Icons.mode_comment_outlined,
    'follow' => Icons.person_add_alt,
    'moment_reaction' => Icons.auto_awesome_outlined,
    'account_warning' ||
    'account_suspended' ||
    'content_removed' => Icons.shield_outlined,
    _ => Icons.notifications_outlined,
  };
  String _relative(DateTime? value) {
    if (value == null) return '';
    final delta = DateTime.now().difference(value);
    if (delta.inMinutes < 1) return 'Vừa xong';
    if (delta.inHours < 1) return '${delta.inMinutes} phút trước';
    if (delta.inDays < 1) return '${delta.inHours} giờ trước';
    if (delta.inDays < 7) return '${delta.inDays} ngày trước';
    return '${value.day}/${value.month}/${value.year}';
  }
}
