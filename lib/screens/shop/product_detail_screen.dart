import 'package:flutter/material.dart';

import '../../data/cart_controller.dart';
import '../../models/product.dart';
import '../../models/seller.dart';
import '../../core/repositories/shop_repository.dart';
import '../../core/repositories/commerce_repositories.dart';
import '../../core/repositories/payment_repository.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../utils/currency_formatter.dart';
import '../../widgets/network_media.dart';
import '../../widgets/shop/shop_cart_button.dart';
import '../../widgets/user_avatar.dart';
import 'cart_screen.dart';
import 'checkout_screen.dart';

class ProductDetailScreen extends StatefulWidget {
  const ProductDetailScreen({
    super.key,
    required this.product,
    required this.seller,
    required this.cartController,
    required this.isFollowing,
    required this.onFollow,
    required this.onSellerProfile,
    this.repository,
    this.addressRepository,
    this.orderRepository,
    this.paymentRepository,
  });

  final Product product;
  final Seller seller;
  final CartController cartController;
  final bool isFollowing;
  final VoidCallback onFollow;
  final VoidCallback onSellerProfile;
  final ShopRepository? repository;
  final AddressRepository? addressRepository;
  final OrderRepository? orderRepository;
  final PaymentRepository? paymentRepository;

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  late String _selectedImage;
  late bool _isFollowing;
  late Product _product;
  late bool _isFavorite;

  @override
  void initState() {
    super.initState();
    _product = widget.product;
    _selectedImage = _product.images.first;
    _isFollowing = widget.isFollowing;
    _isFavorite = widget.product.isFavorite;
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    if (widget.repository == null) return;
    try {
      final product = await widget.repository!.getProduct(widget.product.id);
      if (mounted) {
        setState(() {
          _product = product;
          _selectedImage = product.images.first;
          _isFavorite = product.isFavorite;
        });
      }
    } catch (_) {}
  }

  void _addToCart() {
    if (_product.stock <= 0) return;
    widget.cartController.addProduct(_product);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('Đã thêm ${widget.product.name} vào giỏ.')),
      );
  }

  Future<void> _buyNow() async {
    if (_product.stock <= 0) return;
    await widget.cartController.addProduct(_product);
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => CheckoutScreen(
          cartController: widget.cartController,
          addressRepository: widget.addressRepository,
          orderRepository: widget.orderRepository,
          paymentRepository: widget.paymentRepository,
        ),
      ),
    );
  }

  void _openCart() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => CartScreen(
          cartController: widget.cartController,
          addressRepository: widget.addressRepository,
          orderRepository: widget.orderRepository,
          paymentRepository: widget.paymentRepository,
        ),
      ),
    );
  }

  void _toggleFollow() {
    widget.onFollow();
    setState(() => _isFollowing = !_isFollowing);
  }

  Future<void> _toggleFavorite() async {
    final before = _isFavorite;
    setState(() => _isFavorite = !before);
    try {
      if (_isFavorite) {
        await widget.repository?.favoriteProduct(_product.id);
      } else {
        await widget.repository?.unfavoriteProduct(_product.id);
      }
    } catch (_) {
      if (mounted) setState(() => _isFavorite = before);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const ValueKey('product-detail-screen'),
      appBar: AppBar(
        title: const Text('Chi tiết sản phẩm'),
        actions: [
          IconButton(
            key: const ValueKey('product-detail-favorite'),
            onPressed: _toggleFavorite,
            icon: Icon(
              _isFavorite
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
            ),
          ),
          ShopCartButton(
            controller: widget.cartController,
            onPressed: _openCart,
          ),
          const SizedBox(width: AppSpacing.md),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 900;
              return SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: isWide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _ProductMedia(
                              product: _product,
                              selectedImage: _selectedImage,
                              onImageSelected: (image) =>
                                  setState(() => _selectedImage = image),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xl),
                          Expanded(
                            child: _ProductInformation(
                              product: _product,
                              seller: _product.seller ?? widget.seller,
                              isFollowing: _isFollowing,
                              onFollow: _toggleFollow,
                              onAddToCart: _addToCart,
                              onBuyNow: _buyNow,
                              onSellerProfile: widget.onSellerProfile,
                              onViewShop: () => Navigator.of(context).pop(),
                            ),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _ProductMedia(
                            product: _product,
                            selectedImage: _selectedImage,
                            onImageSelected: (image) =>
                                setState(() => _selectedImage = image),
                          ),
                          const SizedBox(height: AppSpacing.xl),
                          _ProductInformation(
                            product: _product,
                            seller: _product.seller ?? widget.seller,
                            isFollowing: _isFollowing,
                            onFollow: _toggleFollow,
                            onAddToCart: _addToCart,
                            onBuyNow: _buyNow,
                            onSellerProfile: widget.onSellerProfile,
                            onViewShop: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ProductMedia extends StatelessWidget {
  const _ProductMedia({
    required this.product,
    required this.selectedImage,
    required this.onImageSelected,
  });

  final Product product;
  final String selectedImage;
  final ValueChanged<String> onImageSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.extraLarge),
          child: AspectRatio(
            aspectRatio: 1,
            child: NetworkMedia(url: selectedImage),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          height: 72,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: product.images.length,
            separatorBuilder: (context, index) =>
                const SizedBox(width: AppSpacing.sm),
            itemBuilder: (context, index) {
              final image = product.images[index];
              final selected = selectedImage == image;
              return InkWell(
                mouseCursor: SystemMouseCursors.click,
                onTap: () => onImageSelected(image),
                borderRadius: BorderRadius.circular(AppRadius.medium),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 72,
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.medium),
                    border: Border.all(
                      color: selected
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.outlineVariant,
                      width: selected ? 2 : 1,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.small),
                    child: NetworkMedia(url: image),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ProductInformation extends StatelessWidget {
  const _ProductInformation({
    required this.product,
    required this.seller,
    required this.isFollowing,
    required this.onFollow,
    required this.onAddToCart,
    required this.onBuyNow,
    required this.onSellerProfile,
    required this.onViewShop,
  });

  final Product product;
  final Seller seller;
  final bool isFollowing;
  final VoidCallback onFollow;
  final VoidCallback onAddToCart;
  final VoidCallback onBuyNow;
  final VoidCallback onSellerProfile;
  final VoidCallback onViewShop;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (product.badge != null || product.discountPercent != null)
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              if (product.badge case final badge?)
                Chip(label: Text(badge), visualDensity: VisualDensity.compact),
              if (product.discountPercent case final discount?)
                Chip(
                  label: Text('-$discount%'),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          product.name,
          style: Theme.of(
            context,
          ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            const Icon(Icons.star_rounded, color: Color(0xFFF4B740), size: 20),
            const SizedBox(width: AppSpacing.xs),
            Text('${product.rating}'),
            Text(
              ' · Đã bán ${formatSoldCount(product.soldCount)}',
              style: TextStyle(color: colorScheme.onSurfaceVariant),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.md,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              formatVnd(product.price),
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: colorScheme.primary,
                fontWeight: FontWeight.w900,
              ),
            ),
            if (product.originalPrice case final oldPrice?)
              Text(
                formatVnd(oldPrice),
                style: TextStyle(
                  color: colorScheme.outline,
                  decoration: TextDecoration.lineThrough,
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(AppRadius.extraLarge),
            border: Border.all(
              color: colorScheme.outlineVariant.withValues(alpha: .65),
            ),
          ),
          child: Row(
            children: [
              InkWell(
                key: ValueKey('product-detail-seller-${seller.ownerUserId}'),
                mouseCursor: SystemMouseCursors.click,
                onTap: onSellerProfile,
                borderRadius: BorderRadius.circular(28),
                child: UserAvatar(imageUrl: seller.avatarUrl, size: 52),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: InkWell(
                  mouseCursor: SystemMouseCursors.click,
                  onTap: onSellerProfile,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              seller.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          if (seller.isVerified) ...[
                            const SizedBox(width: AppSpacing.xs),
                            Icon(
                              Icons.verified_rounded,
                              size: 16,
                              color: colorScheme.primary,
                            ),
                          ],
                        ],
                      ),
                      Text(
                        '${seller.handle} · ★ ${seller.rating}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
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
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          'Mô tả sản phẩm',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(product.description, style: const TextStyle(height: 1.55)),
        const SizedBox(height: AppSpacing.md),
        Text(
          product.stock > 0 ? 'Còn ${product.stock} sản phẩm' : 'Hết hàng',
          style: TextStyle(
            color: product.stock > 0
                ? colorScheme.onSurfaceVariant
                : colorScheme.error,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                key: ValueKey('detail-add-cart-${product.id}'),
                onPressed: product.stock > 0 ? onAddToCart : null,
                icon: const Icon(Icons.add_shopping_cart_rounded),
                label: const Text('Thêm vào giỏ'),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: FilledButton(
                key: ValueKey('buy-now-${product.id}'),
                onPressed: product.stock > 0 ? onBuyNow : null,
                child: const Text('Mua ngay'),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          width: double.infinity,
          child: TextButton(
            key: const ValueKey('view-shop-button'),
            onPressed: onViewShop,
            child: const Text('Xem shop'),
          ),
        ),
      ],
    );
  }
}
