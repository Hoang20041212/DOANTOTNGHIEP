import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/shop_mock_data.dart';
import '../../data/cart_controller.dart';
import '../../core/repositories/shop_repository.dart';
import '../../core/repositories/commerce_repositories.dart';
import '../../core/repositories/payment_repository.dart';
import '../../core/repositories/media_repository.dart';
import '../../core/repositories/repository_models.dart';
import '../../models/product.dart';
import '../../models/seller.dart';
import '../../models/shop_category.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/shop/featured_product_card.dart';
import '../../widgets/shop/product_card.dart';
import '../../widgets/shop/shop_cart_button.dart';
import '../../widgets/shop/shop_category_chips.dart';
import '../../widgets/shop/shop_right_sidebar.dart';
import '../../widgets/shop/shop_search_bar.dart';
import 'cart_screen.dart';
import 'product_detail_screen.dart';
import 'orders_screen.dart';
import 'seller_center_screen.dart';

class ShopScreen extends StatefulWidget {
  const ShopScreen({
    super.key,
    this.onOpenProfile,
    this.repository,
    this.cartRepository,
    this.addressRepository,
    this.orderRepository,
    this.paymentRepository,
    this.mediaRepository,
    this.enableMockFixtures = false,
  });

  final ValueChanged<String>? onOpenProfile;
  final ShopRepository? repository;
  final CartRepository? cartRepository;
  final AddressRepository? addressRepository;
  final OrderRepository? orderRepository;
  final PaymentRepository? paymentRepository;
  final MediaRepository? mediaRepository;
  final bool enableMockFixtures;

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  static const double _rightSidebarBreakpoint = 1400;
  static const double _contentMaxWidth = 1200;
  static const double _desktopLayoutMaxWidth = 1550;
  static const double _rightSidebarWidth = 310;

  late final CartController _cartController;
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _followedSellerIds = {};
  Timer? _searchDebounce;
  List<Product> _apiProducts = const [];
  List<ShopCategory> _apiCategories = const [];
  bool _isLoading = false;
  String? _error;

  String _selectedCategory = 'Dành cho bạn';
  String _query = '';

  List<Product> get _filteredProducts {
    if (widget.repository != null) return _apiProducts;
    if (!widget.enableMockFixtures) return const <Product>[];
    return ShopMockData.products.where((product) {
      final matchesCategory =
          _selectedCategory == 'Dành cho bạn' ||
          product.category == _selectedCategory;
      return matchesCategory && product.matches(_query);
    }).toList();
  }

  int _columnCount(double width) {
    if (width >= 1200) return 4;
    if (width >= 800) return 3;
    return 2;
  }

  @override
  void initState() {
    super.initState();
    _cartController = CartController(widget.cartRepository);
    if (widget.repository != null) {
      _loadCatalog();
      _cartController.load();
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _cartController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      setState(() => _query = value);
      if (widget.repository != null) _loadProducts();
    });
  }

  Future<void> _loadCatalog() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final categories = await widget.repository!.getCategories();
      if (!mounted) return;
      setState(
        () => _apiCategories = [
          const ShopCategory(id: '', name: 'Dành cho bạn'),
          ...categories,
        ],
      );
      await _loadProducts(showLoading: false);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Không thể tải cửa hàng. Vui lòng thử lại.');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loadProducts({bool showLoading = true}) async {
    if (showLoading && mounted) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    try {
      ShopCategory? selected;
      for (final category in _apiCategories) {
        if (category.name == _selectedCategory) selected = category;
      }
      final page = await widget.repository!.getProducts(
        ProductQuery(search: _query, categoryId: selected?.slug),
      );
      if (mounted) setState(() => _apiProducts = page.items);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Không thể tải sản phẩm. Vui lòng thử lại.');
      }
    } finally {
      if (showLoading && mounted) setState(() => _isLoading = false);
    }
  }

  void _toggleFollow(Seller seller) {
    setState(() {
      if (!_followedSellerIds.add(seller.id)) {
        _followedSellerIds.remove(seller.id);
      }
    });
  }

  Future<void> _addToCart(Product product) async {
    await _cartController.addProduct(product);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            _cartController.error ?? 'Đã thêm ${product.name} vào giỏ.',
          ),
          action: SnackBarAction(label: 'Xem giỏ', onPressed: _openCart),
        ),
      );
  }

  void _openCart() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => CartScreen(
          cartController: _cartController,
          addressRepository: widget.addressRepository,
          orderRepository: widget.orderRepository,
          paymentRepository: widget.paymentRepository,
        ),
      ),
    );
  }

  void _openProduct(Product product) {
    final seller = _sellerFor(product);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => ProductDetailScreen(
          product: product,
          seller: seller,
          cartController: _cartController,
          isFollowing: _followedSellerIds.contains(seller.id),
          onFollow: () => _toggleFollow(seller),
          onSellerProfile: () => widget.onOpenProfile?.call(seller.ownerUserId),
          repository: widget.repository,
          addressRepository: widget.addressRepository,
          orderRepository: widget.orderRepository,
          paymentRepository: widget.paymentRepository,
        ),
      ),
    );
  }

  Seller _sellerFor(Product product) {
    if (product.seller case final seller?) return seller;
    if (widget.enableMockFixtures) {
      return ShopMockData.sellerById(product.sellerId);
    }
    return Seller(
      id: product.sellerId,
      ownerUserId: '',
      name: 'Lume Shop',
      handle: '',
      avatarUrl: '',
      category: '',
      rating: product.rating,
    );
  }

  @override
  Widget build(BuildContext context) {
    final windowWidth = MediaQuery.sizeOf(context).width;
    final showRightSidebar = windowWidth >= _rightSidebarBreakpoint;
    final products = _filteredProducts;
    final content = _ShopContent(
      products: products,
      categories: widget.enableMockFixtures
          ? ShopMockData.categories
          : _apiCategories,
      isLoading: _isLoading,
      error: _error,
      onRetry: _loadCatalog,
      columnCount: _columnCount(windowWidth),
      compact: windowWidth < 700,
      selectedCategory: _selectedCategory,
      query: _query,
      searchController: _searchController,
      onSearchChanged: _onSearchChanged,
      onCategorySelected: (category) {
        setState(() => _selectedCategory = category.name);
        if (widget.repository != null) _loadProducts();
      },
      onProductPressed: _openProduct,
      onAddToCart: _addToCart,
      onFavorite: widget.repository == null
          ? null
          : (product, favorite) async {
              if (favorite) {
                await widget.repository!.favoriteProduct(product.id);
              } else {
                await widget.repository!.unfavoriteProduct(product.id);
              }
            },
      onOpenProfile: widget.onOpenProfile,
      sellerFor: _sellerFor,
    );

    return Scaffold(
      key: const ValueKey('shop-screen'),
      appBar: AppBar(
        titleSpacing: AppSpacing.md,
        title: Text(
          'Shop',
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
        ),
        actions: [
          if (widget.repository != null)
            IconButton(
              key: const ValueKey('seller-center-button'),
              tooltip: 'Kênh người bán',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SellerCenterScreen(
                    shopRepository: widget.repository!,
                    mediaRepository: widget.mediaRepository,
                    orderRepository:
                        widget.orderRepository is SellerOrderRepository
                        ? widget.orderRepository! as SellerOrderRepository
                        : null,
                    shipmentRepository:
                        widget.orderRepository is ShipmentRepository
                        ? widget.orderRepository! as ShipmentRepository
                        : null,
                  ),
                ),
              ),
              icon: const Icon(Icons.storefront_outlined),
            ),
          if (widget.orderRepository != null)
            IconButton(
              key: const ValueKey('shop-orders-button'),
              tooltip: 'Đơn hàng của tôi',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      OrdersScreen(repository: widget.orderRepository!),
                ),
              ),
              icon: const Icon(Icons.receipt_long_outlined),
            ),
          ShopCartButton(controller: _cartController, onPressed: _openCart),
          const SizedBox(width: AppSpacing.md),
        ],
      ),
      body: showRightSidebar
          ? Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: _desktopLayoutMaxWidth,
                ),
                child: Row(
                  children: [
                    Expanded(child: content),
                    const SizedBox(width: AppSpacing.xl),
                    SizedBox(
                      width: _rightSidebarWidth,
                      child: ShopRightSidebar(
                        cartController: _cartController,
                        sellers: widget.enableMockFixtures
                            ? ShopMockData.sellers
                            : products
                            .map((e) => e.seller)
                            .whereType<Seller>()
                            .fold(
                              <String, Seller>{},
                              (map, seller) => map..[seller.id] = seller,
                            )
                            .values
                            .toList(),
                        suggestedProducts: widget.enableMockFixtures
                            ? ShopMockData.products
                                  .where((product) => product.isTrending)
                                  .toList()
                            : products.take(4).toList(),
                        followedSellerIds: _followedSellerIds,
                        onFollow: _toggleFollow,
                        onOpenCart: _openCart,
                        onProductPressed: _openProduct,
                        onSellerPressed: (seller) =>
                            widget.onOpenProfile?.call(seller.ownerUserId),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _contentMaxWidth),
                child: content,
              ),
            ),
    );
  }
}

class _ShopContent extends StatelessWidget {
  const _ShopContent({
    required this.products,
    required this.categories,
    required this.isLoading,
    required this.error,
    required this.onRetry,
    required this.columnCount,
    required this.compact,
    required this.selectedCategory,
    required this.query,
    required this.searchController,
    required this.onSearchChanged,
    required this.onCategorySelected,
    required this.onProductPressed,
    required this.onAddToCart,
    required this.onFavorite,
    required this.onOpenProfile,
    required this.sellerFor,
  });

  final List<Product> products;
  final List<ShopCategory> categories;
  final bool isLoading;
  final String? error;
  final VoidCallback onRetry;
  final int columnCount;
  final bool compact;
  final String selectedCategory;
  final String query;
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<ShopCategory> onCategorySelected;
  final ValueChanged<Product> onProductPressed;
  final ValueChanged<Product> onAddToCart;
  final Future<void> Function(Product, bool)? onFavorite;
  final ValueChanged<String>? onOpenProfile;
  final Seller Function(Product) sellerFor;

  @override
  Widget build(BuildContext context) {
    final horizontalPadding = compact ? AppSpacing.md : AppSpacing.lg;
    final colorScheme = Theme.of(context).colorScheme;
    final featuredProducts = products
        .where((product) => product.isFeatured)
        .toList();

    return CustomScrollView(
      key: const PageStorageKey('shop-scroll-view'),
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              AppSpacing.lg,
              horizontalPadding,
              AppSpacing.md,
            ),
            child: ShopSearchBar(
              controller: searchController,
              onChanged: onSearchChanged,
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
            child: ShopCategoryChips(
              categories: categories,
              selectedCategory: selectedCategory,
              onSelected: onCategorySelected,
            ),
          ),
        ),
        if (query.isEmpty && selectedCategory == 'Dành cho bạn') ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                AppSpacing.xl,
                horizontalPadding,
                AppSpacing.md,
              ),
              child: Text(
                'Nổi bật hôm nay',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w900,
                  letterSpacing: -.3,
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 210,
              child: ListView.separated(
                padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                scrollDirection: Axis.horizontal,
                itemCount: featuredProducts.length,
                separatorBuilder: (context, index) =>
                    const SizedBox(width: AppSpacing.md),
                itemBuilder: (context, index) {
                  final product = featuredProducts[index];
                  return FeaturedProductCard(
                    product: product,
                    seller: sellerFor(product),
                    compact: compact,
                    onPressed: () => onProductPressed(product),
                    onSellerProfile: () =>
                        onOpenProfile?.call(sellerFor(product).ownerUserId),
                  );
                },
              ),
            ),
          ),
        ],
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              AppSpacing.xl,
              horizontalPadding,
              AppSpacing.md,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    query.isEmpty ? 'Khám phá sản phẩm' : 'Kết quả tìm kiếm',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                      letterSpacing: -.3,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    '${products.length} sản phẩm',
                    key: const ValueKey('shop-result-count'),
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (isLoading)
          const SliverFillRemaining(
            child: Center(child: CircularProgressIndicator()),
          )
        else if (error != null)
          SliverFillRemaining(
            child: Center(
              child: FilledButton(onPressed: onRetry, child: Text(error!)),
            ),
          )
        else if (products.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: _EmptyProductResult(),
          )
        else
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              0,
              horizontalPadding,
              AppSpacing.xxl,
            ),
            sliver: SliverGrid(
              key: const ValueKey('shop-product-grid'),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columnCount,
                mainAxisSpacing: AppSpacing.md,
                crossAxisSpacing: AppSpacing.md,
                childAspectRatio: columnCount == 2 ? .58 : .65,
              ),
              delegate: SliverChildBuilderDelegate((context, index) {
                final product = products[index];
                return ProductCard(
                  key: ValueKey(product.id),
                  product: product,
                  seller: sellerFor(product),
                  onTap: () => onProductPressed(product),
                  onAddToCart: () => onAddToCart(product),
                  onFavorite: onFavorite == null
                      ? null
                      : (favorite) => onFavorite!(product, favorite),
                  onSellerProfile: () =>
                      onOpenProfile?.call(sellerFor(product).ownerUserId),
                );
              }, childCount: products.length),
            ),
          ),
      ],
    );
  }
}

class _EmptyProductResult extends StatelessWidget {
  const _EmptyProductResult();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.search_off_rounded,
              size: 48,
              color: colorScheme.outline,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Không tìm thấy sản phẩm',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Hãy thử từ khóa hoặc danh mục khác.',
              style: TextStyle(color: colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
