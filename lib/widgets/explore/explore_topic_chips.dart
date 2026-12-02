import 'package:flutter/material.dart';

import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';

class ExploreTopicChips extends StatelessWidget {
  const ExploreTopicChips({
    super.key,
    required this.topics,
    required this.selectedTopic,
    required this.onSelected,
  });

  final List<String> topics;
  final String selectedTopic;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: topics.length,
        separatorBuilder: (context, index) =>
            const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, index) {
          final topic = topics[index];
          return _ExploreTopicChip(
            key: ValueKey('explore-topic-$topic'),
            topic: topic,
            isSelected: selectedTopic == topic,
            onTap: () => onSelected(topic),
          );
        },
      ),
    );
  }
}

class _ExploreTopicChip extends StatefulWidget {
  const _ExploreTopicChip({
    super.key,
    required this.topic,
    required this.isSelected,
    required this.onTap,
  });

  final String topic;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  State<_ExploreTopicChip> createState() => _ExploreTopicChipState();
}

class _ExploreTopicChipState extends State<_ExploreTopicChip> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Semantics(
      button: true,
      selected: widget.isSelected,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          onTap: widget.onTap,
          child: AnimatedContainer(
            key: widget.isSelected
                ? ValueKey('explore-topic-selected-${widget.topic}')
                : null,
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: widget.isSelected
                  ? colorScheme.primary
                  : _isHovered
                  ? colorScheme.surfaceContainerHighest
                  : colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(
                color: widget.isSelected
                    ? colorScheme.primary
                    : colorScheme.outlineVariant.withValues(alpha: .7),
              ),
            ),
            child: Text(
              widget.topic,
              style: TextStyle(
                color: widget.isSelected
                    ? colorScheme.onPrimary
                    : colorScheme.onSurfaceVariant,
                fontWeight: widget.isSelected
                    ? FontWeight.w700
                    : FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
