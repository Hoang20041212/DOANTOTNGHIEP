import 'package:flutter/material.dart';

import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';

enum ProfileTab { posts, media, shop, about }

extension ProfileTabLabel on ProfileTab {
  String get label => switch (this) {
    ProfileTab.posts => 'Bài viết',
    ProfileTab.media => 'Media',
    ProfileTab.shop => 'Shop',
    ProfileTab.about => 'Giới thiệu',
  };

  IconData get icon => switch (this) {
    ProfileTab.posts => Icons.auto_awesome_mosaic_outlined,
    ProfileTab.media => Icons.perm_media_outlined,
    ProfileTab.shop => Icons.storefront_outlined,
    ProfileTab.about => Icons.person_outline_rounded,
  };
}

class ProfileTabs extends StatelessWidget {
  const ProfileTabs({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final ProfileTab selected;
  final ValueChanged<ProfileTab> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: ProfileTab.values.map((tab) {
          final active = selected == tab;
          return Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: Tooltip(
              message: tab.label,
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: InkWell(
                  key: ValueKey('profile-tab-${tab.name}'),
                  onTap: () => onSelected(tab),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm + 2,
                    ),
                    decoration: BoxDecoration(
                      color: active
                          ? colors.primaryContainer
                          : colors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(
                        color: active
                            ? colors.primary.withValues(alpha: .35)
                            : colors.outlineVariant.withValues(alpha: .65),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(tab.icon, size: 18),
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          tab.label,
                          style: TextStyle(
                            fontWeight: active
                                ? FontWeight.w800
                                : FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
