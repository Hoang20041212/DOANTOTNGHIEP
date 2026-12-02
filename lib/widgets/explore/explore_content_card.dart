import 'package:flutter/material.dart';

import '../../models/explore_item.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_theme.dart';
import '../network_media.dart';
import '../user_avatar.dart';

class ExploreContentCard extends StatefulWidget {
  const ExploreContentCard({
    super.key,
    required this.item,
    required this.onTap,
    this.onCreatorTap,
  });

  final ExploreItem item;
  final VoidCallback onTap;
  final VoidCallback? onCreatorTap;

  @override
  State<ExploreContentCard> createState() => _ExploreContentCardState();
}

class _ExploreContentCardState extends State<ExploreContentCard> {
  bool _isHovered = false;

  String? get _badgeLabel {
    if (widget.item.type == ExploreItemType.video) return 'Video';
    if (widget.item.type == ExploreItemType.shop) return 'Shop';
    if (widget.item.isTrending) return 'Trending';
    return null;
  }

  IconData get _metricIcon => widget.item.type == ExploreItemType.video
      ? Icons.visibility_outlined
      : Icons.favorite_border_rounded;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final colorScheme = Theme.of(context).colorScheme;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: Semantics(
        button: true,
        label: item.title,
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(AppRadius.extraLarge),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(AppRadius.extraLarge),
              border: Border.all(
                color: _isHovered
                    ? colorScheme.primary.withValues(alpha: .35)
                    : colorScheme.outlineVariant.withValues(alpha: .58),
              ),
              boxShadow: _isHovered
                  ? [
                      BoxShadow(
                        color: colorScheme.shadow.withValues(alpha: .1),
                        blurRadius: 18,
                        offset: const Offset(0, 7),
                      ),
                    ]
                  : const [],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.extraLarge),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        AnimatedScale(
                          scale: _isHovered ? 1.035 : 1,
                          duration: const Duration(milliseconds: 140),
                          curve: Curves.easeOutCubic,
                          child: NetworkMedia(
                            url: item.mediaUrl,
                            targetWidth: 720,
                          ),
                        ),
                        AnimatedOpacity(
                          opacity: _isHovered ? 1 : 0,
                          duration: const Duration(milliseconds: 120),
                          child: ColoredBox(
                            color: Colors.black.withValues(alpha: .18),
                            child: const Center(
                              child: Icon(
                                Icons.open_in_full_rounded,
                                color: Colors.white,
                                size: 26,
                              ),
                            ),
                          ),
                        ),
                        if (item.type == ExploreItemType.video)
                          Center(
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: .48),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.play_arrow_rounded,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        if (_badgeLabel case final label?)
                          Positioned(
                            top: AppSpacing.sm,
                            left: AppSpacing.sm,
                            child: _ExploreBadge(
                              label: label,
                              isShop: item.type == ExploreItemType.shop,
                            ),
                          ),
                        if (item.price case final price?)
                          Positioned(
                            right: AppSpacing.sm,
                            bottom: AppSpacing.sm,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: AppSpacing.xs,
                              ),
                              decoration: BoxDecoration(
                                color: colorScheme.surface.withValues(
                                  alpha: .9,
                                ),
                                borderRadius: BorderRadius.circular(
                                  AppRadius.pill,
                                ),
                              ),
                              child: Text(
                                price,
                                style: const TextStyle(
                                  color: AppTheme.brandPink,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        InkWell(
                          key: ValueKey('explore-creator-${item.creatorId}'),
                          mouseCursor: SystemMouseCursors.click,
                          onTap: widget.onCreatorTap,
                          borderRadius: BorderRadius.circular(AppRadius.medium),
                          child: Row(
                            children: [
                              UserAvatar(
                                imageUrl: item.creatorAvatarUrl,
                                size: 24,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  item.creatorName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                              Icon(
                                _metricIcon,
                                size: 14,
                                color: colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Flexible(
                                child: Text(
                                  item.metricLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.labelSmall
                                      ?.copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ExploreBadge extends StatelessWidget {
  const _ExploreBadge({required this.label, required this.isShop});

  final String label;
  final bool isShop;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: isShop
            ? colorScheme.tertiaryContainer.withValues(alpha: .92)
            : colorScheme.primaryContainer.withValues(alpha: .92),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: isShop
              ? colorScheme.onTertiaryContainer
              : colorScheme.onPrimaryContainer,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
