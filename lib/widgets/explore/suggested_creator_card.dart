import 'package:flutter/material.dart';

import '../../models/suggested_creator.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../user_avatar.dart';

class SuggestedCreatorCard extends StatelessWidget {
  const SuggestedCreatorCard({
    super.key,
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
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      key: ValueKey('creator-card-${creator.id}'),
      width: 230,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.extraLarge),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: .65),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            key: ValueKey('creator-profile-${creator.userId}'),
            mouseCursor: SystemMouseCursors.click,
            onTap: onProfile,
            borderRadius: BorderRadius.circular(28),
            child: UserAvatar(imageUrl: creator.avatarUrl, size: 48),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  mouseCursor: SystemMouseCursors.click,
                  onTap: onProfile,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        creator.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        creator.handle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  creator.bio,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  child: isFollowing
                      ? OutlinedButton(
                          key: ValueKey('creator-follow-${creator.id}'),
                          onPressed: onFollow,
                          child: const Text('Đã theo dõi'),
                        )
                      : FilledButton.tonal(
                          key: ValueKey('creator-follow-${creator.id}'),
                          onPressed: onFollow,
                          child: const Text('Theo dõi'),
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
