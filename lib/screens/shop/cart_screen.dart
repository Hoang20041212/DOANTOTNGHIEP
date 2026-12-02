import 'package:flutter/material.dart';

import '../../data/cart_controller.dart';
import '../../core/repositories/commerce_repositories.dart';
import '../../core/repositories/payment_repository.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../utils/currency_formatter.dart';
import '../../widgets/shop/cart_item_card.dart';
import 'checkout_screen.dart';

class CartScreen extends StatelessWidget {
  const CartScreen({
    super.key,
    required this.cartController,
    this.addressRepository,
    this.orderRepository,
    this.paymentRepository,
  });

  final CartController cartController;
  final AddressRepository? addressRepository;
  final OrderRepository? orderRepository;
  final PaymentRepository? paymentRepository;

  void _showError(BuildContext context) {
    final error = cartController.error;
    if (error != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
    }
  }

  void _openCheckout(BuildContext context) {
    if (!cartController.hasSelectedItems) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Hãy chọn ít nhất một sản phẩm.')),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => CheckoutScreen(
          cartController: cartController,
          addressRepository: addressRepository,
          orderRepository: orderRepository,
          paymentRepository: paymentRepository,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: cartController,
      builder: (context, child) => Scaffold(
        key: const ValueKey('cart-screen'),
        appBar: AppBar(
          title: Text('Giỏ hàng (${cartController.totalQuantity})'),
        ),
        body: cartController.items.isEmpty
            ? const _EmptyCart()
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    itemCount: cartController.items.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: AppSpacing.md),
                    itemBuilder: (context, index) {
                      final item = cartController.items[index];
                      return CartItemCard(
                        item: item,
                        onSelectedChanged: (_) =>
                            cartController.toggleSelected(item.product.id),
                        onIncrement: () async {
                          await cartController.increment(item.product.id);
                          if (context.mounted) _showError(context);
                        },
                        onDecrement: () async {
                          await cartController.decrement(item.product.id);
                          if (context.mounted) _showError(context);
                        },
                        onRemove: () async {
                          await cartController.remove(item.product.id);
                          if (context.mounted) _showError(context);
                        },
                      );
                    },
                  ),
                ),
              ),
        bottomNavigationBar: cartController.items.isEmpty
            ? null
            : _CartSummary(
                cartController: cartController,
                onCheckout: () => _openCheckout(context),
              ),
      ),
    );
  }
}

class _EmptyCart extends StatelessWidget {
  const _EmptyCart();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(AppRadius.extraLarge),
              ),
              child: Icon(
                Icons.shopping_basket_outlined,
                size: 42,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Giỏ hàng đang trống',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Hãy thêm một sản phẩm bạn yêu thích từ Shop.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _CartSummary extends StatelessWidget {
  const _CartSummary({required this.cartController, required this.onCheckout});

  final CartController cartController;
  final VoidCallback onCheckout;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: colorScheme.surface,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 600;
                  final summary = Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _SummaryRow(
                        label: 'Tổng sản phẩm',
                        value: '${cartController.selectedQuantity}',
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      _SummaryRow(
                        label: 'Tạm tính',
                        value: formatVnd(cartController.subtotal),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      _SummaryRow(
                        label: 'Tổng tiền',
                        value: formatVnd(cartController.subtotal),
                        emphasized: true,
                      ),
                    ],
                  );

                  if (compact) {
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        summary,
                        const SizedBox(height: AppSpacing.md),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            key: const ValueKey('cart-checkout-button'),
                            onPressed: onCheckout,
                            child: const Text('Thanh toán'),
                          ),
                        ),
                      ],
                    );
                  }

                  return Row(
                    children: [
                      Expanded(child: summary),
                      const SizedBox(width: AppSpacing.xl),
                      FilledButton(
                        key: const ValueKey('cart-checkout-button'),
                        onPressed: onCheckout,
                        child: const Text('Thanh toán'),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(label),
        const Spacer(),
        Text(
          value,
          key: emphasized ? const ValueKey('cart-total-value') : null,
          style: TextStyle(
            color: emphasized ? Theme.of(context).colorScheme.primary : null,
            fontWeight: emphasized ? FontWeight.w900 : FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
