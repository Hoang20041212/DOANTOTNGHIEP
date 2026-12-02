import 'package:flutter/material.dart';

import '../../models/shop_category.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';

class ShopCategoryChips extends StatelessWidget {
  const ShopCategoryChips({
    super.key,
    required this.categories,
    required this.selectedCategory,
    required this.onSelected,
  });

  final List<ShopCategory> categories;
  final String selectedCategory;
  final ValueChanged<ShopCategory> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: categories.length,
        separatorBuilder: (context, index) =>
            const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, index) {
          final category = categories[index];
          final isSelected = selectedCategory == category.name;
          final colorScheme = Theme.of(context).colorScheme;
          return Semantics(
            selected: isSelected,
            button: true,
            child: InkWell(
              key: ValueKey('shop-category-${category.name}'),
              mouseCursor: SystemMouseCursors.click,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              onTap: () => onSelected(category),
              child: AnimatedContainer(
                key: isSelected
                    ? ValueKey('shop-category-selected-${category.name}')
                    : null,
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? colorScheme.primary
                      : colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(
                    color: isSelected
                        ? colorScheme.primary
                        : colorScheme.outlineVariant.withValues(alpha: .7),
                  ),
                ),
                child: Text(
                  category.name,
                  style: TextStyle(
                    color: isSelected
                        ? colorScheme.onPrimary
                        : colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
