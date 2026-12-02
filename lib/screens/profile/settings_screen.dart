import 'package:flutter/material.dart';

import '../../core/repositories/notification_repository.dart';
import '../../models/app_notification.dart';
import '../../theme/app_spacing.dart';
import '../notifications/activity_center_screen.dart';
import '../../services/push_notification_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    this.onLogout,
    this.notificationRepository,
    this.pushNotificationService,
    this.onOpenPost,
  });

  final VoidCallback? onLogout;
  final NotificationRepository? notificationRepository;
  final PushNotificationService? pushNotificationService;
  final ValueChanged<String>? onOpenPost;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  ThemeMode _themeMode = ThemeMode.system;
  NotificationPreferences? _preferences = const NotificationPreferences();
  bool _savingPreferences = false;
  bool _privateAccount = false;
  bool _showActivity = true;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
    widget.pushNotificationService?.addListener(_pushChanged);
    widget.pushNotificationService?.refreshPermissionState();
  }

  void _pushChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.pushNotificationService?.removeListener(_pushChanged);
    super.dispose();
  }

  Future<void> _requestPushPermission() async {
    final service = widget.pushNotificationService;
    if (service == null) return;
    final status = await service.requestPermission();
    if (!mounted) return;
    if (status == PushPermissionState.denied) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Bạn có thể bật lại trong Cài đặt hệ thống hoặc cài đặt quyền của trình duyệt.',
          ),
        ),
      );
    }
  }

  String get _pushStatusLabel =>
      switch (widget.pushNotificationService?.permissionState) {
        PushPermissionState.enabled => 'Đã bật',
        PushPermissionState.denied => 'Bị từ chối',
        PushPermissionState.notDetermined => 'Chưa bật',
        _ => 'Chưa cấu hình',
      };

  Future<void> _loadPreferences() async {
    final repository = widget.notificationRepository;
    if (repository == null) return;
    try {
      final value = await repository.getPreferences();
      if (mounted) setState(() => _preferences = value);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Không thể tải cài đặt thông báo.')),
        );
      }
    }
  }

  Future<void> _savePreferences(NotificationPreferences value) async {
    final repository = widget.notificationRepository;
    if (_savingPreferences) return;
    if (repository == null) {
      setState(() => _preferences = value);
      return;
    }
    setState(() {
      _preferences = value;
      _savingPreferences = true;
    });
    try {
      final saved = await repository.updatePreferences(value);
      if (mounted) setState(() => _preferences = saved);
    } catch (_) {
      await _loadPreferences();
    } finally {
      if (mounted) setState(() => _savingPreferences = false);
    }
  }

  Future<void> _confirmLogout() async {
    if (widget.onLogout == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Chưa có phiên đăng nhập để đăng xuất.')),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey('logout-confirmation-dialog'),
        title: const Text('Đăng xuất khỏi Lume?'),
        content: const Text('Bạn có muốn đăng xuất khỏi Lume?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            key: const ValueKey('confirm-logout-button'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final logout = widget.onLogout!;
    logout();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const ValueKey('settings-screen'),
      appBar: AppBar(title: const Text('Cài đặt')),
      floatingActionButton: FloatingActionButton.small(
        key: const ValueKey('logout-button'),
        tooltip: 'Đăng xuất',
        onPressed: _confirmLogout,
        child: const Icon(Icons.logout_rounded),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            cacheExtent: 3000,
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              const _SectionTitle('Tài khoản'),
              const ListTile(
                leading: Icon(Icons.badge_outlined),
                title: Text('Thông tin cá nhân'),
                trailing: Icon(Icons.chevron_right_rounded),
              ),
              const ListTile(
                leading: Icon(Icons.shield_outlined),
                title: Text('Bảo mật'),
                subtitle: Text('Sẽ được hoàn thiện cùng hệ thống tài khoản'),
                trailing: Icon(Icons.chevron_right_rounded),
              ),
              const _SectionTitle('Giao diện'),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                child: SegmentedButton<ThemeMode>(
                  key: const ValueKey('settings-theme-selector'),
                  segments: const [
                    ButtonSegment(
                      value: ThemeMode.system,
                      icon: Icon(Icons.brightness_auto_outlined),
                      label: Text('Hệ thống'),
                    ),
                    ButtonSegment(
                      value: ThemeMode.light,
                      icon: Icon(Icons.light_mode_outlined),
                      label: Text('Sáng'),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      icon: Icon(Icons.dark_mode_outlined),
                      label: Text('Tối'),
                    ),
                  ],
                  selected: {_themeMode},
                  onSelectionChanged: (selection) =>
                      setState(() => _themeMode = selection.first),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Text(
                  'Lựa chọn đang được lưu local cho màn hình này; kết nối ThemeMode toàn ứng dụng sẽ thực hiện ở phase cấu hình ứng dụng.',
                ),
              ),
              const _SectionTitle('Thông báo'),
              ListTile(
                key: const ValueKey('settings-push-permission'),
                leading: const Icon(Icons.notifications_active_outlined),
                title: const Text('Push notifications'),
                subtitle: Text(_pushStatusLabel),
                trailing:
                    widget.pushNotificationService?.canRequestPermission == true
                    ? FilledButton(
                        key: const ValueKey('settings-enable-push-button'),
                        onPressed: _requestPushPermission,
                        child: const Text('Bật thông báo'),
                      )
                    : null,
              ),
              if (widget.pushNotificationService?.permissionState ==
                  PushPermissionState.denied)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  child: Text(
                    'Bạn có thể bật lại trong Cài đặt hệ thống hoặc cài đặt quyền của trình duyệt.',
                  ),
                ),
              SwitchListTile(
                key: const ValueKey('settings-push-toggle'),
                value: _preferences?.pushEnabled ?? true,
                onChanged: _preferences == null
                    ? null
                    : (value) => _savePreferences(
                        _preferences!.copyWith(pushEnabled: value),
                      ),
                title: const Text('Thông báo đẩy'),
                secondary: const Icon(Icons.notifications_outlined),
              ),
              SwitchListTile(
                key: const ValueKey('settings-message-toggle'),
                value: _preferences?.messages ?? true,
                onChanged: _preferences == null
                    ? null
                    : (value) => _savePreferences(
                        _preferences!.copyWith(messages: value),
                      ),
                title: const Text('Tin nhắn'),
                secondary: const Icon(Icons.chat_bubble_outline_rounded),
              ),
              SwitchListTile(
                key: const ValueKey('settings-shop-toggle'),
                value: _preferences?.ordersShopping ?? true,
                onChanged: _preferences == null
                    ? null
                    : (value) => _savePreferences(
                        _preferences!.copyWith(ordersShopping: value),
                      ),
                title: const Text('Shop'),
                secondary: const Icon(Icons.storefront_outlined),
              ),
              _preferenceSwitch(
                'Tương tác bài viết',
                Icons.favorite_outline,
                _preferences?.socialInteractions ?? true,
                (value) => _preferences!.copyWith(socialInteractions: value),
              ),
              _preferenceSwitch(
                'Bình luận & trả lời',
                Icons.mode_comment_outlined,
                _preferences?.commentsReplies ?? true,
                (value) => _preferences!.copyWith(commentsReplies: value),
              ),
              _preferenceSwitch(
                'Người theo dõi',
                Icons.person_add_alt,
                _preferences?.followers ?? true,
                (value) => _preferences!.copyWith(followers: value),
              ),
              _preferenceSwitch(
                'Khoảnh khắc',
                Icons.auto_awesome_outlined,
                _preferences?.moments ?? true,
                (value) => _preferences!.copyWith(moments: value),
              ),
              const SwitchListTile(
                value: true,
                onChanged: null,
                title: Text('Hệ thống & tài khoản'),
                subtitle: Text('Luôn bật cho trạng thái quan trọng'),
                secondary: Icon(Icons.shield_outlined),
              ),
              if (widget.notificationRepository != null)
                ListTile(
                  key: const ValueKey('settings-activity-center'),
                  leading: const Icon(Icons.history_rounded),
                  title: const Text('Hoạt động của bạn'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => ActivityCenterScreen(
                        repository: widget.notificationRepository!,
                        onOpenPost: widget.onOpenPost,
                      ),
                    ),
                  ),
                ),
              const _SectionTitle('Quyền riêng tư'),
              SwitchListTile(
                key: const ValueKey('settings-private-toggle'),
                value: _privateAccount,
                onChanged: (value) => setState(() => _privateAccount = value),
                title: const Text('Tài khoản riêng tư'),
                secondary: const Icon(Icons.lock_outline_rounded),
              ),
              SwitchListTile(
                key: const ValueKey('settings-activity-toggle'),
                value: _showActivity,
                onChanged: (value) => setState(() => _showActivity = value),
                title: const Text('Hiển thị trạng thái hoạt động'),
                secondary: const Icon(Icons.online_prediction_rounded),
              ),
              const _SectionTitle('Khác'),
              const ListTile(title: Text('Điều khoản sử dụng')),
              const ListTile(title: Text('Chính sách quyền riêng tư')),
              const ListTile(
                title: Text('Giới thiệu Lume'),
                trailing: Text('v1.0 UI'),
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                key: const ValueKey('logout-button-secondary'),
                onPressed: _confirmLogout,
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Đăng xuất'),
              ),
              const SizedBox(height: AppSpacing.xxl),
            ],
          ),
        ),
      ),
    );
  }

  Widget _preferenceSwitch(
    String title,
    IconData icon,
    bool value,
    NotificationPreferences Function(bool) update,
  ) => SwitchListTile(
    value: value,
    onChanged: _preferences == null
        ? null
        : (next) => _savePreferences(update(next)),
    title: Text(title),
    secondary: Icon(icon),
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.md,
      AppSpacing.lg,
      AppSpacing.md,
      AppSpacing.sm,
    ),
    child: Text(
      title,
      style: Theme.of(
        context,
      ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
    ),
  );
}
