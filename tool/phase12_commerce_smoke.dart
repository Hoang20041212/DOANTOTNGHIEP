import 'dart:convert';
import 'dart:io';

import 'package:social_commerce_app/core/api/api_client.dart';
import 'package:social_commerce_app/core/api/token_storage.dart';
import 'package:social_commerce_app/core/repositories/repository_models.dart';
import 'package:social_commerce_app/models/commerce.dart';
import 'package:social_commerce_app/repositories/api/auth_repository_impl.dart';
import 'package:social_commerce_app/repositories/api/commerce_repository_impl.dart';
import 'package:social_commerce_app/repositories/api/shop_repository_impl.dart';

Future<void> main() async {
  const baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000/api/v1',
  );
  final storage = MemoryTokenStorage();
  final client = ApiClient(tokenStorage: storage, baseUrl: baseUrl);
  final auth = AuthRepositoryImpl(client: client, storage: storage);
  final shop = ShopRepositoryImpl(client);
  final cart = CartRepositoryImpl(client);
  final addresses = AddressRepositoryImpl(client);
  final orders = OrderRepositoryImpl(client);

  final user = await auth.login(
    const LoginInput(identifier: 'demo@lume.vn', password: 'Lume123!'),
  );
  final categories = await shop.getCategories();
  final search = await shop.getProducts(
    const ProductQuery(search: 'Lume', sort: 'popular'),
  );
  if (search.items.isEmpty) throw StateError('Không có product seed để smoke.');
  final product = search.items.first;
  await shop.favoriteProduct(product.id);
  final favorited = await shop.getProduct(product.id);
  final stockBefore = favorited.stock;

  final added = await cart.addItem(product.id, 1);
  final addedItem = added.items.firstWhere(
    (item) => item.product.id == product.id,
  );

  final restoredStorage = MemoryTokenStorage(
    accessToken: await storage.readAccessToken(),
    refreshToken: await storage.readRefreshToken(),
  );
  final restoredClient = ApiClient(
    tokenStorage: restoredStorage,
    baseUrl: baseUrl,
  );
  final restoredCart = CartRepositoryImpl(restoredClient);
  final cartAfterRestart = await restoredCart.getCart();
  final persisted = cartAfterRestart.items.any(
    (item) => item.id == addedItem.id,
  );

  final existingAddresses = await addresses.getAddresses();
  final address = existingAddresses.isNotEmpty
      ? existingAddresses.first
      : await addresses.createAddress(
          const AddressInput(
            receiverName: 'Lume Demo',
            phone: '0901234567',
            province: 'TP Hồ Chí Minh',
            district: 'Quận 1',
            ward: 'Bến Nghé',
            addressLine: '1 Nguyễn Huệ',
            isDefault: true,
          ),
        );
  final order = await orders.createOrder(
    addressId: address.id,
    shippingMethod: 'standard',
    paymentMethod: 'cod',
    cartItemIds: [addedItem.id],
  );
  final productAfter = await shop.getProduct(product.id);
  final cartAfterOrder = await restoredCart.getCart();
  final orderList = await orders.getOrders();
  final detail = await orders.getOrder(order.id);

  stdout.writeln(
    jsonEncode({
      'login_user_id': user.id,
      'categories': categories.length,
      'search_results': search.items.length,
      'favorite_persisted': favorited.isFavorite,
      'product_detail_loaded': favorited.id == product.id,
      'cart_persisted_after_restart': persisted,
      'order_id': order.id,
      'order_code': order.orderCode,
      'payment_method': order.paymentMethod,
      'payment_status': order.paymentStatus,
      'stock_decreased': productAfter.stock == stockBefore - 1,
      'purchased_item_removed': !cartAfterOrder.items.any(
        (item) => item.id == addedItem.id,
      ),
      'order_in_list': orderList.any((item) => item.id == order.id),
      'order_detail_snapshot':
          detail.items.isNotEmpty &&
          detail.items.first.productName == product.name,
    }),
  );
}
