import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:social_commerce_app/data/cart_controller.dart';
import 'package:social_commerce_app/data/shop_mock_data.dart';
import 'package:social_commerce_app/screens/shop/checkout_screen.dart';
import 'package:social_commerce_app/screens/shop/shop_screen.dart';
import 'package:social_commerce_app/theme/app_theme.dart';
import 'package:social_commerce_app/utils/currency_formatter.dart';

void main() {
  Future<void> pumpShop(WidgetTester tester, {required Size size}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const ShopScreen(enableMockFixtures: true),
      ),
    );
    await tester.pump();
  }

  testWidgets('Shop renders search, featured products and product grid', (
    tester,
  ) async {
    await pumpShop(tester, size: const Size(1200, 1000));

    expect(find.byKey(const ValueKey('shop-screen')), findsOneWidget);
    expect(find.byKey(const ValueKey('shop-search-field')), findsOneWidget);
    expect(find.text('Nổi bật hôm nay'), findsOneWidget);
    expect(find.byKey(const ValueKey('shop-product-grid')), findsOneWidget);
    expect(find.text('20 sản phẩm'), findsOneWidget);
  });

  testWidgets('Shop category filters mock products', (tester) async {
    await pumpShop(tester, size: const Size(1200, 1000));

    await tester.tap(find.byKey(const ValueKey('shop-category-Thời trang')));
    await tester.pump(const Duration(milliseconds: 220));

    expect(
      find.byKey(const ValueKey('shop-category-selected-Thời trang')),
      findsOneWidget,
    );
    expect(find.text('2 sản phẩm'), findsOneWidget);
  });

  testWidgets('Shop search filters products by name', (tester) async {
    await pumpShop(tester, size: const Size(1000, 1000));

    await tester.enterText(
      find.byKey(const ValueKey('shop-search-field')),
      'Tai nghe Mono Buds',
    );
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('1 sản phẩm'), findsOneWidget);
    expect(find.text('Tai nghe Mono Buds'), findsNWidgets(2));
  });

  testWidgets('Cart badge, duplicate add, quantity, total and remove work', (
    tester,
  ) async {
    await pumpShop(tester, size: const Size(1000, 1200));

    final addButton = find.byKey(const ValueKey('add-cart-product_01'));
    await tester.tap(addButton);
    await tester.pump();
    await tester.tap(addButton);
    await tester.pump();

    expect(find.byKey(const ValueKey('shop-cart-badge')), findsOneWidget);
    expect(find.text('2'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('shop-cart-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byKey(const ValueKey('cart-screen')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('cart-quantity-product_01')),
      findsOneWidget,
    );
    expect(find.text(formatVnd(578000)), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('cart-plus-product_01')));
    await tester.pump();
    expect(find.text(formatVnd(867000)), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('cart-minus-product_01')));
    await tester.pump();
    expect(find.text(formatVnd(578000)), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('cart-remove-product_01')));
    await tester.pump();
    expect(find.text('Giỏ hàng đang trống'), findsOneWidget);
  });

  testWidgets('Shop shows right sidebar from 1400px', (tester) async {
    await pumpShop(tester, size: const Size(1600, 1000));

    expect(find.byKey(const ValueKey('shop-right-sidebar')), findsOneWidget);
    expect(find.text('Giỏ hàng nhanh'), findsOneWidget);
  });

  testWidgets('Shop hides right sidebar below 1400px', (tester) async {
    await pumpShop(tester, size: const Size(1200, 900));

    expect(find.byKey(const ValueKey('shop-right-sidebar')), findsNothing);
  });

  testWidgets('Shop mobile renders two-column grid without overflow', (
    tester,
  ) async {
    await pumpShop(tester, size: const Size(390, 844));

    final grid = tester.widget<SliverGrid>(
      find.byKey(const ValueKey('shop-product-grid')),
    );
    final delegate =
        grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;

    expect(delegate.crossAxisCount, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Product card opens Product Detail screen', (tester) async {
    await pumpShop(tester, size: const Size(1000, 1200));

    await tester.tap(find.byKey(const ValueKey('product-card-product_01')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byKey(const ValueKey('product-detail-screen')), findsOneWidget);
    expect(find.text('Chi tiết sản phẩm'), findsOneWidget);
  });

  testWidgets('Checkout selects payment and shows success dialog', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1500);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = CartController()
      ..addProduct(ShopMockData.products.first);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: CheckoutScreen(cartController: controller),
      ),
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('checkout-screen')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('payment-momo')));
    await tester.pump(const Duration(milliseconds: 180));
    expect(find.byKey(const ValueKey('payment-selected-momo')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('place-order-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byKey(const ValueKey('order-success-dialog')), findsOneWidget);
    expect(find.text('Đặt hàng thành công'), findsOneWidget);
  });
}
