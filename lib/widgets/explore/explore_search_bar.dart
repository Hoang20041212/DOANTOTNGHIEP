import 'package:flutter/material.dart';

import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';

class ExploreSearchBar extends StatefulWidget {
  const ExploreSearchBar({
    super.key,
    required this.controller,
    required this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  State<ExploreSearchBar> createState() => _ExploreSearchBarState();
}

class _ExploreSearchBarState extends State<ExploreSearchBar> {
  late final FocusNode _focusNode;
  bool _isHovered = false;
  bool _hasFocus = false;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode()..addListener(_handleFocusChanged);
  }

  void _handleFocusChanged() {
    if (mounted) setState(() => _hasFocus = _focusNode.hasFocus);
  }

  void _clear() {
    widget.controller.clear();
    widget.onChanged('');
    setState(() {});
    _focusNode.requestFocus();
  }

  @override
  void dispose() {
    _focusNode
      ..removeListener(_handleFocusChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isActive = _hasFocus || _isHovered;

    return MouseRegion(
      cursor: SystemMouseCursors.text,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AppRadius.extraLarge),
          border: Border.all(
            color: isActive
                ? colorScheme.primary.withValues(alpha: .7)
                : colorScheme.outlineVariant.withValues(alpha: .7),
            width: _hasFocus ? 1.5 : 1,
          ),
          boxShadow: _hasFocus
              ? [
                  BoxShadow(
                    color: colorScheme.primary.withValues(alpha: .08),
                    blurRadius: 18,
                    offset: const Offset(0, 5),
                  ),
                ]
              : const [],
        ),
        child: TextField(
          key: const ValueKey('explore-search-field'),
          controller: widget.controller,
          focusNode: _focusNode,
          onChanged: (value) {
            setState(() {});
            widget.onChanged(value);
          },
          textInputAction: TextInputAction.search,
          onSubmitted: widget.onSubmitted,
          decoration: InputDecoration(
            hintText: 'Tìm kiếm trên Lume...',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: widget.controller.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Xóa tìm kiếm',
                    onPressed: _clear,
                    icon: const Icon(Icons.close_rounded),
                  ),
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.md,
            ),
          ),
        ),
      ),
    );
  }
}
