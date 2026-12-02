import 'package:flutter/material.dart';

import '../../core/app_dependencies.dart';
import '../../core/repositories/repository_models.dart';
import '../../data/cart_controller.dart';
import '../../data/explore_controller.dart';
import '../../models/product.dart';
import '../../models/seller.dart';
import '../../theme/app_spacing.dart';
import '../home/post_detail_screen.dart';
import '../shop/product_detail_screen.dart';
import 'hashtag_detail_screen.dart';

class PostRouteScreen extends StatelessWidget {
  const PostRouteScreen({
    super.key,
    required this.id,
    required this.dependencies,
    this.onOpenProfile,
  });
  final String id;
  final AppDependencies dependencies;
  final ValueChanged<String>? onOpenProfile;
  @override
  Widget build(BuildContext context) => PostDetailScreen(
    repository: dependencies.postRepository,
    postId: id,
    onOpenProfile: onOpenProfile,
    onOpenHashtag: (name) => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HashtagRouteScreen(
          name: name,
          dependencies: dependencies,
          onOpenProfile: onOpenProfile,
        ),
      ),
    ),
  );
}

class HashtagRouteScreen extends StatefulWidget {
  const HashtagRouteScreen({
    super.key,
    required this.name,
    required this.dependencies,
    this.onOpenProfile,
  });
  final String name;
  final AppDependencies dependencies;
  final ValueChanged<String>? onOpenProfile;
  @override
  State<HashtagRouteScreen> createState() => _HashtagRouteScreenState();
}

class _HashtagRouteScreenState extends State<HashtagRouteScreen> {
  late final ExploreController controller;
  @override
  void initState() {
    super.initState();
    controller = ExploreController(
      widget.dependencies.exploreRepository,
      widget.dependencies.userRepository,
      postRepository: widget.dependencies.postRepository,
      shopRepository: widget.dependencies.shopRepository,
    );
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => HashtagDetailScreen(
    name: widget.name,
    controller: controller,
    onOpenProfile: widget.onOpenProfile,
    onOpenHashtag: (name) => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HashtagDetailScreen(
          name: name,
          controller: controller,
          onOpenProfile: widget.onOpenProfile,
        ),
      ),
    ),
  );
}

class ProductRouteScreen extends StatefulWidget {
  const ProductRouteScreen({
    super.key,
    required this.id,
    required this.dependencies,
    this.onOpenProfile,
  });
  final String id;
  final AppDependencies dependencies;
  final ValueChanged<String>? onOpenProfile;
  @override
  State<ProductRouteScreen> createState() => _ProductRouteScreenState();
}

class _ProductRouteScreenState extends State<ProductRouteScreen> {
  Product? product;
  CartController? cart;
  Object? error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final value = await widget.dependencies.shopRepository.getProduct(
        widget.id,
      );
      final controller = CartController(widget.dependencies.cartRepository);
      await controller.load();
      if (mounted) {
        setState(() {
          product = value;
          cart = controller;
        });
      } else {
        controller.dispose();
      }
    } catch (value) {
      if (mounted) {
        setState(() => error = value);
      }
    }
  }

  @override
  void dispose() {
    cart?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (error != null) {
      return const Scaffold(
        body: Center(child: Text('Nội dung này không còn khả dụng.')),
      );
    }
    final item = product;
    final seller = item?.seller;
    final cartController = cart;
    if (item == null || seller == null || cartController == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return ProductDetailScreen(
      product: item,
      seller: seller,
      cartController: cartController,
      isFollowing: false,
      onFollow: () =>
          widget.dependencies.userRepository.follow(seller.ownerUserId),
      onSellerProfile: () => widget.onOpenProfile?.call(seller.ownerUserId),
      repository: widget.dependencies.shopRepository,
      addressRepository: widget.dependencies.addressRepository,
      orderRepository: widget.dependencies.orderRepository,
      paymentRepository: widget.dependencies.paymentRepository,
    );
  }
}

class ShopRouteScreen extends StatefulWidget {
  const ShopRouteScreen({
    super.key,
    required this.id,
    required this.dependencies,
    this.onOpenProduct,
    this.onOpenProfile,
  });
  final String id;
  final AppDependencies dependencies;
  final ValueChanged<String>? onOpenProduct;
  final ValueChanged<String>? onOpenProfile;
  @override
  State<ShopRouteScreen> createState() => _ShopRouteScreenState();
}

class _ShopRouteScreenState extends State<ShopRouteScreen> {
  Seller? seller;
  List<Product> products = const [];
  Object? error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final values = await Future.wait<Object>([
        widget.dependencies.shopRepository.getShop(widget.id),
        widget.dependencies.shopRepository.getShopProducts(
          widget.id,
          const ProductQuery(),
        ),
      ]);
      final page = values[1] as PaginatedResult<Product>;
      if (mounted) {
        setState(() {
          seller = values[0] as Seller;
          products = page.items;
        });
      }
    } catch (value) {
      if (mounted) {
        setState(() => error = value);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(seller?.name ?? 'Shop')),
    body: error != null
        ? const Center(child: Text('Shop không còn khả dụng.'))
        : seller == null
        ? const Center(child: CircularProgressIndicator())
        : ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              ListTile(
                leading: CircleAvatar(
                  backgroundImage: seller!.avatarUrl.isEmpty
                      ? null
                      : NetworkImage(seller!.avatarUrl),
                ),
                title: Text(seller!.name),
                subtitle: Text(
                  '${seller!.rating.toStringAsFixed(1)}★ · ${seller!.description}',
                ),
                onTap: () => widget.onOpenProfile?.call(seller!.ownerUserId),
              ),
              const Divider(),
              ...products.map(
                (item) => ListTile(
                  key: ValueKey('shop-product-${item.id}'),
                  leading: item.imageUrl.isEmpty
                      ? const Icon(Icons.inventory_2_outlined)
                      : Image.network(
                          item.imageUrl,
                          width: 56,
                          height: 56,
                          fit: BoxFit.cover,
                        ),
                  title: Text(item.name),
                  subtitle: Text('${item.price} đ'),
                  onTap: () => widget.onOpenProduct?.call(item.id),
                ),
              ),
            ],
          ),
  );
}
