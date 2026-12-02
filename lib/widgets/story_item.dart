import 'package:flutter/material.dart';

import '../models/story.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_theme.dart';
import 'network_media.dart';

class StoryItem extends StatelessWidget {
  const StoryItem({super.key, required this.story, this.isCurrentUser = false});

  final Story story;
  final bool isCurrentUser;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: SizedBox(
        width: 76,
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    gradient: story.isViewed
                        ? null
                        : const LinearGradient(
                            colors: [AppTheme.brand, AppTheme.brandPink],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                    borderRadius: BorderRadius.circular(AppRadius.extraLarge),
                    border: story.isViewed
                        ? Border.all(
                            color: colorScheme.outlineVariant,
                            width: 1.5,
                          )
                        : null,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: colorScheme.surface,
                      borderRadius: BorderRadius.circular(
                        AppRadius.extraLarge - 2,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.large),
                      child: NetworkMedia(
                        url: story.avatarUrl,
                        icon: Icons.person_rounded,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: isCurrentUser
                          ? colorScheme.primary
                          : colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(AppRadius.small),
                      border: Border.all(color: colorScheme.surface, width: 2),
                    ),
                    child: Icon(
                      isCurrentUser
                          ? Icons.add_rounded
                          : Icons.auto_awesome_rounded,
                      size: 13,
                      color: isCurrentUser
                          ? colorScheme.onPrimary
                          : colorScheme.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              story.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
  }
}
