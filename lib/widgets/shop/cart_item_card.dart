import 'package:flutter/material.dart';

import '../../models/cart_item.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../utils/currency_formatter.dart';
import '../network_media.dart';

class CartItemCard extends StatelessWidget {
  const CartItemCard({
    super.key,
    required this.item,
    required this.onSelectedChanged,
    required this.onIncrement,
    required this.onDecrement,
    required this.onRemove,
  });

  final CartItem item;
  final ValueChanged<bool?> onSelectedChanged;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final product = item.product;
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      key: ValueKey('cart-item-${product.id}'),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.extraLarge),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: .65),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Checkbox(value: item.isSelected, onChanged: onSelectedChanged),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.large),
            child: SizedBox.square(
              dimension: 78,
              child: NetworkMedia(url: product.imageUrl),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  formatVnd(product.price),
                  style: TextStyle(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    _QuantityButton(
                      key: ValueKey('cart-minus-${product.id}'),
                      tooltip: 'Giảm số lượng',
                      icon: Icons.remove_rounded,
                      onPressed: item.quantity > 1 ? onDecrement : null,
                    ),
                    SizedBox(
                      width: 34,
                      child: Text(
                        '${item.quantity}',
                        key: ValueKey('cart-quantity-${product.id}'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    _QuantityButton(
                      key: ValueKey('cart-plus-${product.id}'),
                      tooltip: 'Tăng số lượng',
                      icon: Icons.add_rounded,
                      onPressed: onIncrement,
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            key: ValueKey('cart-remove-${product.id}'),
            tooltip: 'Xóa sản phẩm',
            onPressed: onRemove,
            color: colorScheme.error,
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ],
      ),
    );
  }
}

class _QuantityButton extends StatelessWidget {
  const _QuantityButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton.outlined(
      tooltip: tooltip,
      onPressed: onPressed,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints.tightFor(width: 32, height: 32),
      padding: EdgeInsets.zero,
      icon: Icon(icon, size: 17),
    );
  }
}
