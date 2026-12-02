import 'package:flutter/material.dart';

import '../../core/repositories/repository_models.dart';
import '../../core/repositories/shop_repository.dart';
import '../../data/shop_mock_data.dart';
import '../../models/product.dart';
import '../../models/seller.dart';
import '../../models/user_profile.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../utils/currency_formatter.dart';
import '../network_media.dart';

class ProfileShopGrid extends StatefulWidget {
  const ProfileShopGrid({
    super.key,
    required this.profile,
    required this.onViewShop,
    this.repository,
    this.onProductPressed,
    this.enableMockFixtures = false,
  });

  final UserProfile profile;
  final ShopRepository? repository;
  final VoidCallback onViewShop;
  final ValueChanged<Product>? onProductPressed;
  final bool enableMockFixtures;

  @override
  State<ProfileShopGrid> createState() => _ProfileShopGridState();
}

class _ProfileShopGridState extends State<ProfileShopGrid> {
  Seller? _shop;
  List<Product> _products = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ProfileShopGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile.id != widget.profile.id ||
        oldWidget.repository != widget.repository) {
      _load();
    }
  }

  Future<void> _load() async {
    final repository = widget.repository;
    if (repository == null) {
      setState(() {
        if (widget.enableMockFixtures) {
          _products = ShopMockData.products
              .where((product) => widget.profile.productIds.contains(product.id))
              .toList();
        } else {
          _error = 'Không thể tải gian hàng.';
        }
        _loading = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final shop = await repository.getUserShop(widget.profile.id);
      final PaginatedResult<Product> page = await repository.getShopProducts(
        shop.id,
        const ProductQuery(),
      );
      if (!mounted) return;
      setState(() {
        _shop = shop;
        _products = page.items;
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Không thể tải gian hàng.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.xxl),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return Center(
        child: FilledButton.tonal(onPressed: _load, child: Text(_error!)),
      );
    }
    if (_products.isEmpty) {
      return const Padding(
        key: ValueKey('profile-shop-empty'),
        padding: EdgeInsets.all(AppSpacing.xxl),
        child: Center(child: Text('Chưa có sản phẩm')),
      );
    }
    return Column(
      key: const ValueKey('profile-shop-grid'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${_products.length} sản phẩm · ${_shop?.rating ?? widget.profile.shopRating} ★',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            TextButton(
              onPressed: widget.onViewShop,
              child: const Text('Xem toàn bộ gian hàng'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 720 ? 3 : 2;
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _products.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: AppSpacing.md,
                mainAxisSpacing: AppSpacing.md,
                childAspectRatio: .72,
              ),
              itemBuilder: (context, index) => _ProductPreview(
                product: _products[index],
                onTap: widget.onProductPressed == null
                    ? null
                    : () => widget.onProductPressed!(_products[index]),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _ProductPreview extends StatefulWidget {
  const _ProductPreview({required this.product, this.onTap});
  final Product product;
  final VoidCallback? onTap;

  @override
  State<_ProductPreview> createState() => _ProductPreviewState();
}

class _ProductPreviewState extends State<_ProductPreview> {
  bool hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => hovered = true),
      onExit: (_) => setState(() => hovered = false),
      child: InkWell(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(AppRadius.large),
            border: Border.all(
              color: hovered
                  ? colors.primary.withValues(alpha: .35)
                  : colors.outlineVariant.withValues(alpha: .65),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: NetworkMedia(url: widget.product.imageUrl)),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      formatVnd(widget.product.price),
                      style: TextStyle(
                        color: colors.primary,
                        fontWeight: FontWeight.w900,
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
