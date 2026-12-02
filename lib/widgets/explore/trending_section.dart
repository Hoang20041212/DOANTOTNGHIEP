import 'package:flutter/material.dart';

import '../../models/trending_topic.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';

class TrendingSection extends StatelessWidget {
  const TrendingSection({
    super.key,
    required this.topics,
    required this.onTopicPressed,
  });

  final List<TrendingTopic> topics;
  final ValueChanged<TrendingTopic> onTopicPressed;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.local_fire_department_outlined,
              size: 21,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              'Đang được quan tâm',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          height: 70,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: topics.length,
            separatorBuilder: (context, index) =>
                const SizedBox(width: AppSpacing.sm),
            itemBuilder: (context, index) => _TrendingTopicTile(
              topic: topics[index],
              onTap: () => onTopicPressed(topics[index]),
            ),
          ),
        ),
      ],
    );
  }
}

class _TrendingTopicTile extends StatefulWidget {
  const _TrendingTopicTile({required this.topic, required this.onTap});

  final TrendingTopic topic;
  final VoidCallback onTap;

  @override
  State<_TrendingTopicTile> createState() => _TrendingTopicTileState();
}

class _TrendingTopicTileState extends State<_TrendingTopicTile> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(AppRadius.large),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 190,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: _isHovered
                ? colorScheme.surfaceContainerHighest
                : colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(AppRadius.large),
            border: Border.all(
              color: _isHovered
                  ? colorScheme.primary.withValues(alpha: .32)
                  : colorScheme.outlineVariant.withValues(alpha: .55),
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.trending_up_rounded,
                size: 20,
                color: colorScheme.primary,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.topic.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      widget.topic.postCount,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
