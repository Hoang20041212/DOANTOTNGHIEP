import 'package:flutter/material.dart';

import '../core/repositories/shop_repository.dart';
import '../data/explore_controller.dart';
import '../models/product.dart';
import 'home_right_sidebar_real.dart';

/// Canonical Home sidebar. Data comes only from the Explore and Shop APIs.
/// When repositories are unavailable it renders an empty surface, never demo
/// creators, trends, or products.
class HomeRightSidebar extends StatelessWidget {
  const HomeRightSidebar({
    super.key,
    this.controller,
    this.shopRepository,
    this.onOpenProfile,
    this.onOpenProduct,
    this.onOpenTrend,
    this.onOpenShop,
  });

  final ExploreController? controller;
  final ShopRepository? shopRepository;
  final ValueChanged<String>? onOpenProfile;
  final ValueChanged<Product>? onOpenProduct;
  final ValueChanged<String>? onOpenTrend;
  final VoidCallback? onOpenShop;

  @override
  Widget build(BuildContext context) => HomeRightSidebarReal(
    controller: controller,
    shopRepository: shopRepository,
    onOpenProfile: onOpenProfile,
    onOpenProduct: onOpenProduct,
    onOpenTrend: onOpenTrend,
    onOpenShop: onOpenShop,
  );
}
