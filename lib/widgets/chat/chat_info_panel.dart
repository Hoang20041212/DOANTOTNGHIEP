import 'package:flutter/material.dart';

import '../../models/chat_user.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../network_media.dart';
import '../user_avatar.dart';

class ChatInfoPanel extends StatefulWidget {
  const ChatInfoPanel({
    super.key,
    required this.user,
    this.sharedMediaUrls = const [],
    required this.onProfile,
    this.onSearch,
  });

  final ChatUser user;
  final List<String> sharedMediaUrls;
  final VoidCallback onProfile;
  final VoidCallback? onSearch;

  @override
  State<ChatInfoPanel> createState() => _ChatInfoPanelState();
}

class _ChatInfoPanelState extends State<ChatInfoPanel> {
  bool _isMuted = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final user = widget.user;
    return ListView(
      key: const ValueKey('chat-info-panel'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Center(
          child: InkWell(
            key: ValueKey('chat-info-profile-${user.id}'),
            mouseCursor: SystemMouseCursors.click,
            onTap: widget.onProfile,
            borderRadius: BorderRadius.circular(46),
            child: UserAvatar(
              imageUrl: user.avatarUrl,
              size: 84,
              showOnline: user.isOnline,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        InkWell(
          mouseCursor: SystemMouseCursors.click,
          onTap: widget.onProfile,
          child: Text(
            user.displayName,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          user.username,
          textAlign: TextAlign.center,
          style: TextStyle(color: colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          user.isOnline ? 'Đang hoạt động' : user.lastActive,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: user.isOnline
                ? colorScheme.primary
                : colorScheme.onSurfaceVariant,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _InfoAction(
              icon: Icons.person_outline_rounded,
              label: 'Trang cá nhân',
              onPressed: widget.onProfile,
            ),
            if (widget.onSearch != null) ...[
              const SizedBox(width: AppSpacing.sm),
              _InfoAction(
                icon: Icons.search_rounded,
                label: 'Tìm kiếm',
                onPressed: widget.onSearch!,
              ),
            ],
          ],
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
          child: Divider(height: 1),
        ),
        Text(
          'Ảnh đã chia sẻ',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: AppSpacing.md),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: widget.sharedMediaUrls.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: AppSpacing.xs,
            crossAxisSpacing: AppSpacing.xs,
          ),
          itemBuilder: (context, index) => ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.small),
            child: NetworkMedia(url: widget.sharedMediaUrls[index]),
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
          child: Divider(height: 1),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Tắt thông báo'),
          secondary: const Icon(Icons.notifications_off_outlined),
          value: _isMuted,
          onChanged: (value) => setState(() => _isMuted = value),
        ),
      ],
    );
  }
}

class _InfoAction extends StatelessWidget {
  const _InfoAction({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(AppRadius.large),
        child: Container(
          width: 92,
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(AppRadius.large),
          ),
          child: Column(
            children: [
              Icon(icon),
              const SizedBox(height: AppSpacing.xs),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
