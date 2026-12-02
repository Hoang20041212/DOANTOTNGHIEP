import 'package:flutter/material.dart';

import '../../core/repositories/notification_repository.dart';
import '../../models/app_notification.dart';
import '../../theme/app_spacing.dart';

class ActivityCenterScreen extends StatefulWidget {
  const ActivityCenterScreen({
    super.key,
    required this.repository,
    this.onOpenPost,
  });
  final NotificationRepository repository;
  final ValueChanged<String>? onOpenPost;

  @override
  State<ActivityCenterScreen> createState() => _ActivityCenterScreenState();
}

class _ActivityCenterScreenState extends State<ActivityCenterScreen> {
  String _kind = 'liked-posts';
  bool _loading = true;
  String? _error;
  List<ActivityEntry> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await widget.repository.getActivity(_kind);
      if (mounted) setState(() => _items = items);
    } catch (_) {
      if (mounted) setState(() => _error = 'Không thể tải hoạt động.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    key: const ValueKey('activity-center'),
    appBar: AppBar(title: const Text('Hoạt động của bạn')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.all(AppSpacing.md),
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'liked-posts', label: Text('Đã thích')),
                  ButtonSegment(value: 'saved-posts', label: Text('Đã lưu')),
                  ButtonSegment(value: 'comments', label: Text('Bình luận')),
                ],
                selected: {_kind},
                onSelectionChanged: (value) {
                  _kind = value.first;
                  _load();
                },
              ),
            ),
            Expanded(child: _body()),
          ],
        ),
      ),
    ),
  );

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: FilledButton(onPressed: _load, child: Text(_error!)),
      );
    }
    if (_items.isEmpty) return const Center(child: Text('Chưa có hoạt động.'));
    return ListView.separated(
      itemCount: _items.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (_, index) {
        final item = _items[index];
        return ListTile(
          key: ValueKey('activity-${item.id}'),
          leading: Icon(switch (item.type) {
            'liked' => Icons.favorite_outline,
            'saved' => Icons.bookmark_outline,
            _ => Icons.mode_comment_outlined,
          }),
          title: Text(
            item.preview?.isNotEmpty == true
                ? item.preview!
                : _label(item.type),
          ),
          subtitle: Text(_label(item.type)),
          onTap: item.postId == null
              ? null
              : () => widget.onOpenPost?.call(item.postId!),
        );
      },
    );
  }

  String _label(String type) => switch (type) {
    'liked' => 'Bài viết đã thích',
    'saved' => 'Bài viết đã lưu',
    _ => 'Bình luận của bạn',
  };
}
