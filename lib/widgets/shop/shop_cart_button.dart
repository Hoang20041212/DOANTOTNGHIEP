import 'package:flutter/material.dart';

import '../../data/cart_controller.dart';
import '../../theme/app_theme.dart';

class ShopCartButton extends StatelessWidget {
  const ShopCartButton({
    super.key,
    required this.controller,
    required this.onPressed,
  });

  final CartController controller;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) => Stack(
        clipBehavior: Clip.none,
        children: [
          IconButton(
            key: const ValueKey('shop-cart-button'),
            tooltip: 'Giỏ hàng',
            onPressed: onPressed,
            icon: const Icon(Icons.shopping_bag_outlined),
          ),
          if (controller.totalQuantity > 0)
            Positioned(
              key: const ValueKey('shop-cart-badge'),
              right: 2,
              top: 2,
              child: Container(
                constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: AppTheme.like,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '${controller.totalQuantity}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
