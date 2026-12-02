import 'package:flutter/material.dart';

import '../../models/product.dart';
import '../../models/seller.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_theme.dart';
import '../../utils/currency_formatter.dart';
import '../network_media.dart';
import '../user_avatar.dart';

class ProductCard extends StatefulWidget {
  const ProductCard({
    super.key,
    required this.product,
    required this.seller,
    required this.onTap,
    required this.onAddToCart,
    this.onSellerProfile,
    this.onFavorite,
  });

  final Product product;
  final Seller seller;
  final VoidCallback onTap;
  final VoidCallback onAddToCart;
  final VoidCallback? onSellerProfile;
  final Future<void> Function(bool favorite)? onFavorite;

  @override
  State<ProductCard> createState() => _ProductCardState();
}

class _ProductCardState extends State<ProductCard> {
  late bool _isFavorite;
  bool _isHovered = false;

  @override
  void initState() {
    super.initState();
    _isFavorite = widget.product.isFavorite;
  }

  Future<void> _toggleFavorite() async {
    final before = _isFavorite;
    setState(() => _isFavorite = !before);
    try {
      await widget.onFavorite?.call(_isFavorite);
    } catch (_) {
      if (mounted) setState(() => _isFavorite = before);
    }
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final seller = widget.seller;
    final colorScheme = Theme.of(context).colorScheme;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: InkWell(
        key: ValueKey('product-card-${product.id}'),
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
                  : colorScheme.outlineVariant.withValues(alpha: .62),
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
                        child: NetworkMedia(
                          url: product.imageUrl,
                          targetWidth: 480,
                        ),
                      ),
                      Positioned(
                        top: AppSpacing.sm,
                        right: AppSpacing.sm,
                        child: IconButton.filledTonal(
                          key: ValueKey('favorite-${product.id}'),
                          tooltip: _isFavorite
                              ? 'Bỏ yêu thích'
                              : 'Thêm vào yêu thích',
                          onPressed: _toggleFavorite,
                          icon: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 120),
                            transitionBuilder: (child, animation) =>
                                ScaleTransition(scale: animation, child: child),
                            child: Icon(
                              _isFavorite
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              key: ValueKey(_isFavorite),
                              color: _isFavorite ? AppTheme.like : null,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: AppSpacing.sm,
                        top: AppSpacing.sm,
                        right: 52,
                        child: Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: [
                            if (product.discountPercent case final discount?)
                              _ProductBadge(label: '-$discount%'),
                            if (product.badge case final badge?)
                              _ProductBadge(label: badge, tonal: true),
                          ],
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
                        product.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            formatVnd(product.price),
                            style: TextStyle(
                              color: colorScheme.primary,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          if (product.originalPrice case final oldPrice?)
                            Text(
                              formatVnd(oldPrice),
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    color: colorScheme.outline,
                                    decoration: TextDecoration.lineThrough,
                                  ),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      InkWell(
                        key: ValueKey('product-seller-${seller.ownerUserId}'),
                        mouseCursor: SystemMouseCursors.click,
                        onTap: widget.onSellerProfile,
                        borderRadius: BorderRadius.circular(AppRadius.medium),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              size: 16,
                              color: Color(0xFFF4B740),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Text(
                              '${product.rating}',
                              style: Theme.of(context).textTheme.labelMedium,
                            ),
                            Expanded(
                              child: Text(
                                ' · Đã bán ${formatSoldCount(product.soldCount)}',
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
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          UserAvatar(imageUrl: seller.avatarUrl, size: 24),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    seller.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.labelMedium,
                                  ),
                                ),
                                if (seller.isVerified) ...[
                                  const SizedBox(width: AppSpacing.xs),
                                  Icon(
                                    Icons.verified_rounded,
                                    size: 14,
                                    color: colorScheme.primary,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          IconButton.filled(
                            key: ValueKey('add-cart-${product.id}'),
                            tooltip: 'Thêm vào giỏ',
                            onPressed: widget.onAddToCart,
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(
                              Icons.add_shopping_cart_rounded,
                              size: 18,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProductBadge extends StatelessWidget {
  const _ProductBadge({required this.label, this.tonal = false});

  final String label;
  final bool tonal;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: tonal
            ? colorScheme.tertiaryContainer.withValues(alpha: .94)
            : colorScheme.primaryContainer.withValues(alpha: .94),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: tonal
              ? colorScheme.onTertiaryContainer
              : colorScheme.onPrimaryContainer,
          fontSize: 10,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}
