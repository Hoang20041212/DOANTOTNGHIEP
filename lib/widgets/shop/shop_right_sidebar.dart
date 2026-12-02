import 'package:flutter/material.dart';

import '../../data/cart_controller.dart';
import '../../models/product.dart';
import '../../models/seller.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_theme.dart';
import '../../utils/currency_formatter.dart';
import '../network_media.dart';
import '../user_avatar.dart';

class ShopRightSidebar extends StatelessWidget {
  const ShopRightSidebar({
    super.key,
    required this.cartController,
    required this.sellers,
    required this.suggestedProducts,
    required this.followedSellerIds,
    required this.onFollow,
    required this.onOpenCart,
    required this.onProductPressed,
    required this.onSellerPressed,
  });

  final CartController cartController;
  final List<Seller> sellers;
  final List<Product> suggestedProducts;
  final Set<String> followedSellerIds;
  final ValueChanged<Seller> onFollow;
  final VoidCallback onOpenCart;
  final ValueChanged<Product> onProductPressed;
  final ValueChanged<Seller> onSellerPressed;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: cartController,
      builder: (context, child) => ListView(
        key: const ValueKey('shop-right-sidebar'),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.xxl,
        ),
        children: [
          const _SidebarTitle(
            title: 'Giỏ hàng nhanh',
            icon: Icons.shopping_bag_outlined,
          ),
          const SizedBox(height: AppSpacing.md),
          if (cartController.items.isEmpty)
            _EmptyQuickCart(onBrowse: () {})
          else ...[
            ...cartController.items
                .take(2)
                .map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadius.medium),
                          child: SizedBox.square(
                            dimension: 52,
                            child: NetworkMedia(url: item.product.imageUrl),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.product.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                '${item.quantity} × ${formatVnd(item.product.price)}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            Row(
              children: [
                Text(
                  'Tạm tính',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const Spacer(),
                Text(
                  formatVnd(cartController.subtotal),
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            FilledButton.tonalIcon(
              onPressed: onOpenCart,
              icon: const Icon(Icons.shopping_cart_checkout_rounded),
              label: const Text('Xem giỏ hàng'),
            ),
          ],
          const _SidebarDivider(),
          const _SidebarTitle(
            title: 'Shop đang nổi',
            icon: Icons.storefront_rounded,
          ),
          const SizedBox(height: AppSpacing.sm),
          ...sellers
              .take(3)
              .map(
                (seller) => _SellerTile(
                  seller: seller,
                  isFollowing: followedSellerIds.contains(seller.id),
                  onFollow: () => onFollow(seller),
                  onProfile: () => onSellerPressed(seller),
                ),
              ),
          const _SidebarDivider(),
          const _SidebarTitle(
            title: 'Có thể bạn thích',
            icon: Icons.auto_awesome_rounded,
          ),
          const SizedBox(height: AppSpacing.sm),
          ...suggestedProducts
              .take(3)
              .map(
                (product) => _SuggestedProductTile(
                  product: product,
                  onTap: () => onProductPressed(product),
                ),
              ),
        ],
      ),
    );
  }
}

class _SidebarTitle extends StatelessWidget {
  const _SidebarTitle({required this.title, required this.icon});

  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}

class _EmptyQuickCart extends StatelessWidget {
  const _EmptyQuickCart({required this.onBrowse});

  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.large),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: .6),
        ),
      ),
      child: Column(
        children: [
          Icon(Icons.shopping_basket_outlined, color: colorScheme.outline),
          const SizedBox(height: AppSpacing.sm),
          const Text('Chưa có sản phẩm trong giỏ', textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _SellerTile extends StatelessWidget {
  const _SellerTile({
    required this.seller,
    required this.isFollowing,
    required this.onFollow,
    required this.onProfile,
  });

  final Seller seller;
  final bool isFollowing;
  final VoidCallback onFollow;
  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          InkWell(
            key: ValueKey('shop-sidebar-seller-${seller.ownerUserId}'),
            mouseCursor: SystemMouseCursors.click,
            onTap: onProfile,
            borderRadius: BorderRadius.circular(24),
            child: UserAvatar(imageUrl: seller.avatarUrl, size: 40),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: InkWell(
              mouseCursor: SystemMouseCursors.click,
              onTap: onProfile,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          seller.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      if (seller.isVerified) ...[
                        const SizedBox(width: AppSpacing.xs),
                        Icon(
                          Icons.verified_rounded,
                          size: 14,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ],
                    ],
                  ),
                  Text(
                    '${seller.category} · ★ ${seller.rating}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          TextButton(
            onPressed: onFollow,
            child: Text(isFollowing ? 'Đã theo dõi' : 'Theo dõi'),
          ),
        ],
      ),
    );
  }
}

class _SuggestedProductTile extends StatelessWidget {
  const _SuggestedProductTile({required this.product, required this.onTap});

  final Product product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      mouseCursor: SystemMouseCursors.click,
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.medium),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.medium),
              child: SizedBox.square(
                dimension: 56,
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
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    formatVnd(product.price),
                    style: const TextStyle(
                      color: AppTheme.brandPink,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SidebarDivider extends StatelessWidget {
  const _SidebarDivider();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: Divider(
        height: 1,
        color: Theme.of(
          context,
        ).colorScheme.outlineVariant.withValues(alpha: .6),
      ),
    );
  }
}
