import 'package:flutter/material.dart';

import '../../models/user_profile.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../utils/social_count_formatter.dart';
import '../network_media.dart';

class ProfileHeader extends StatelessWidget {
  const ProfileHeader({
    super.key,
    required this.profile,
    required this.compact,
    required this.onEdit,
    required this.onSettings,
    required this.onFollow,
    required this.onMessage,
    required this.onFollowers,
    required this.onFollowing,
  });

  final UserProfile profile;
  final bool compact;
  final VoidCallback onEdit;
  final VoidCallback onSettings;
  final VoidCallback onFollow;
  final VoidCallback onMessage;
  final VoidCallback onFollowers;
  final VoidCallback onFollowing;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final avatarSize = compact ? 84.0 : 116.0;
    return Container(
      key: const ValueKey('profile-header'),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(
          compact ? AppRadius.large : AppRadius.extraLarge,
        ),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: .7)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: compact ? 126 : 170,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                NetworkMedia(url: profile.coverUrl),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: [
                        colors.primary.withValues(alpha: .12),
                        colors.tertiary.withValues(alpha: .3),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.lg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Transform.translate(
                  offset: Offset(0, -avatarSize * .36),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _ProfileAvatar(
                        imageUrl: profile.avatarUrl,
                        size: avatarSize,
                        verified: profile.isVerified,
                      ),
                      const Spacer(),
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                        child: _Actions(
                          profile: profile,
                          compact: compact,
                          onEdit: onEdit,
                          onSettings: onSettings,
                          onFollow: onFollow,
                          onMessage: onMessage,
                        ),
                      ),
                    ],
                  ),
                ),
                Transform.translate(
                  offset: Offset(0, compact ? -24 : -32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              profile.displayName,
                              key: const ValueKey('profile-display-name'),
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.w900),
                            ),
                          ),
                          if (profile.isVerified) ...[
                            const SizedBox(width: AppSpacing.sm),
                            Tooltip(
                              message: 'Tài khoản đã xác minh trên Lume',
                              child: Icon(
                                Icons.auto_awesome_rounded,
                                size: 19,
                                color: colors.primary,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        profile.username,
                        key: const ValueKey('profile-username'),
                        style: TextStyle(color: colors.onSurfaceVariant),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(profile.bio, style: const TextStyle(height: 1.45)),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.md,
                        runSpacing: AppSpacing.sm,
                        children: [
                          if (profile.location.isNotEmpty)
                            _Meta(
                              icon: Icons.location_on_outlined,
                              text: profile.location,
                            ),
                          if (profile.website.isNotEmpty)
                            _Meta(
                              icon: Icons.link_rounded,
                              text: profile.website,
                              accent: true,
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Row(
                        children: [
                          Expanded(
                            child: _Stat(
                              key: const ValueKey('profile-post-stat'),
                              value: formatSocialCount(profile.postCount),
                              label: 'Bài viết',
                            ),
                          ),
                          Expanded(
                            child: _Stat(
                              key: const ValueKey('profile-followers-stat'),
                              value: formatSocialCount(profile.followersCount),
                              label: 'Người theo dõi',
                              onTap: onFollowers,
                            ),
                          ),
                          Expanded(
                            child: _Stat(
                              key: const ValueKey('profile-following-stat'),
                              value: formatSocialCount(profile.followingCount),
                              label: 'Đang theo dõi',
                              onTap: onFollowing,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileAvatar extends StatefulWidget {
  const _ProfileAvatar({
    required this.imageUrl,
    required this.size,
    required this.verified,
  });

  final String imageUrl;
  final double size;
  final bool verified;

  @override
  State<_ProfileAvatar> createState() => _ProfileAvatarState();
}

class _ProfileAvatarState extends State<_ProfileAvatar> {
  bool hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return MouseRegion(
      onEnter: (_) => setState(() => hovered = true),
      onExit: (_) => setState(() => hovered = false),
      child: AnimatedScale(
        scale: hovered ? 1.025 : 1,
        duration: const Duration(milliseconds: 180),
        child: Container(
          width: widget.size,
          height: widget.size,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(colors: [colors.primary, colors.tertiary]),
            boxShadow: [
              BoxShadow(
                color: colors.shadow.withValues(alpha: .2),
                blurRadius: 18,
              ),
            ],
          ),
          child: ClipOval(child: NetworkMedia(url: widget.imageUrl)),
        ),
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.profile,
    required this.compact,
    required this.onEdit,
    required this.onSettings,
    required this.onFollow,
    required this.onMessage,
  });

  final UserProfile profile;
  final bool compact;
  final VoidCallback onEdit;
  final VoidCallback onSettings;
  final VoidCallback onFollow;
  final VoidCallback onMessage;

  @override
  Widget build(BuildContext context) {
    if (profile.isCurrentUser) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          OutlinedButton.icon(
            key: const ValueKey('edit-profile-button'),
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: compact
                ? const Text('Chỉnh sửa')
                : const Text('Chỉnh sửa trang cá nhân'),
          ),
          const SizedBox(width: AppSpacing.sm),
          IconButton.filledTonal(
            key: const ValueKey('settings-button'),
            tooltip: 'Cài đặt',
            onPressed: onSettings,
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        FilledButton(
          key: const ValueKey('follow-profile-button'),
          onPressed: onFollow,
          child: Text(profile.isFollowing ? 'Đang theo dõi' : 'Theo dõi'),
        ),
        const SizedBox(width: AppSpacing.sm),
        IconButton.filledTonal(
          key: const ValueKey('message-profile-button'),
          tooltip: 'Nhắn tin',
          onPressed: onMessage,
          icon: const Icon(Icons.chat_bubble_outline_rounded),
        ),
        if (!compact) ...[
          const SizedBox(width: AppSpacing.xs),
          IconButton(
            tooltip: 'Thêm tùy chọn',
            onPressed: () {},
            icon: const Icon(Icons.more_horiz_rounded),
          ),
        ],
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    super.key,
    required this.value,
    required this.label,
    this.onTap,
  });

  final String value;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.medium),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text, this.accent = false});

  final IconData icon;
  final String text;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final color = accent
        ? Theme.of(context).colorScheme.primary
        : Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(width: AppSpacing.xs),
        Text(text, style: TextStyle(color: color, fontSize: 13)),
      ],
    );
  }
}
