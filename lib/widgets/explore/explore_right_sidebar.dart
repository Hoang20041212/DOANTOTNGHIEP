import 'package:flutter/material.dart';

import '../../models/explore_item.dart';
import '../../models/suggested_creator.dart';
import '../../models/trending_topic.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_theme.dart';
import '../network_media.dart';
import '../user_avatar.dart';

class ExploreRightSidebar extends StatelessWidget {
  const ExploreRightSidebar({
    super.key,
    required this.topics,
    required this.creators,
    required this.shopItems,
    required this.followedCreatorIds,
    required this.onFollow,
    required this.onTopicPressed,
    required this.onItemPressed,
    required this.onCreatorPressed,
  });

  final List<TrendingTopic> topics;
  final List<SuggestedCreator> creators;
  final List<ExploreItem> shopItems;
  final Set<String> followedCreatorIds;
  final ValueChanged<SuggestedCreator> onFollow;
  final ValueChanged<TrendingTopic> onTopicPressed;
  final ValueChanged<ExploreItem> onItemPressed;
  final ValueChanged<SuggestedCreator> onCreatorPressed;

  @override
  Widget build(BuildContext context) {
    return ListView(
      key: const ValueKey('explore-right-sidebar'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      children: [
        const _SidebarTitle(
          title: 'Xu hướng hôm nay',
          icon: Icons.bolt_rounded,
        ),
        const SizedBox(height: AppSpacing.sm),
        ...topics
            .take(5)
            .map(
              (topic) => _SidebarTrend(
                topic: topic,
                onTap: () => onTopicPressed(topic),
              ),
            ),
        const _SidebarDivider(),
        const _SidebarTitle(
          title: 'Creator nổi bật',
          icon: Icons.auto_awesome_rounded,
        ),
        const SizedBox(height: AppSpacing.sm),
        ...creators
            .take(3)
            .map(
              (creator) => _SidebarCreator(
                creator: creator,
                isFollowing: followedCreatorIds.contains(creator.id),
                onFollow: () => onFollow(creator),
                onProfile: () => onCreatorPressed(creator),
              ),
            ),
        const _SidebarDivider(),
        const _SidebarTitle(
          title: 'Shop nổi bật',
          icon: Icons.shopping_bag_outlined,
        ),
        const SizedBox(height: AppSpacing.sm),
        ...shopItems
            .take(3)
            .map(
              (item) =>
                  _SidebarProduct(item: item, onTap: () => onItemPressed(item)),
            ),
      ],
    );
  }
}

class _SidebarTitle extends StatelessWidget {
  const _SidebarTitle({required this.title, required this.icon});

  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}

class _SidebarTrend extends StatelessWidget {
  const _SidebarTrend({required this.topic, required this.onTap});

  final TrendingTopic topic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return InkWell(
      mouseCursor: SystemMouseCursors.click,
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.medium),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    topic.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    topic.postCount,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.north_east_rounded,
              size: 17,
              color: colorScheme.outline,
            ),
          ],
        ),
      ),
    );
  }
}

class _SidebarCreator extends StatelessWidget {
  const _SidebarCreator({
    required this.creator,
    required this.isFollowing,
    required this.onFollow,
    required this.onProfile,
  });

  final SuggestedCreator creator;
  final bool isFollowing;
  final VoidCallback onFollow;
  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          InkWell(
            key: ValueKey('sidebar-creator-${creator.userId}'),
            mouseCursor: SystemMouseCursors.click,
            onTap: onProfile,
            borderRadius: BorderRadius.circular(24),
            child: UserAvatar(imageUrl: creator.avatarUrl, size: 40),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: InkWell(
              mouseCursor: SystemMouseCursors.click,
              onTap: onProfile,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    creator.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    creator.handle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          TextButton(
            onPressed: onFollow,
            child: Text(isFollowing ? 'Đã theo dõi' : 'Theo dõi'),
          ),
        ],
      ),
    );
  }
}

class _SidebarProduct extends StatelessWidget {
  const _SidebarProduct({required this.item, required this.onTap});

  final ExploreItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      mouseCursor: SystemMouseCursors.click,
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.medium),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.medium),
              child: SizedBox.square(
                dimension: 56,
                child: NetworkMedia(url: item.mediaUrl),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    item.price ?? '',
                    style: const TextStyle(
                      color: AppTheme.brandPink,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SidebarDivider extends StatelessWidget {
  const _SidebarDivider();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: Divider(
        height: 1,
        color: Theme.of(
          context,
        ).colorScheme.outlineVariant.withValues(alpha: .6),
      ),
    );
  }
}
