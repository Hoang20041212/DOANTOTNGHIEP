import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:social_commerce_app/core/api/api_client.dart';
import 'package:social_commerce_app/core/api/token_storage.dart';
import 'package:social_commerce_app/core/repositories/commerce_repositories.dart';
import 'package:social_commerce_app/core/repositories/repository_models.dart';
import 'package:social_commerce_app/data/cart_controller.dart';
import 'package:social_commerce_app/models/cart_item.dart';
import 'package:social_commerce_app/models/product.dart';
import 'package:social_commerce_app/repositories/api/commerce_repository_impl.dart';
import 'package:social_commerce_app/repositories/api/shop_repository_impl.dart';

import 'helpers/fake_http_adapter.dart';

void main() {
  const productJson = <String, dynamic>{
    'id': 'product-1',
    'name': 'Tai nghe Lume',
    'thumbnail': 'https://example.test/p.jpg',
    'price': 289000,
    'original_price': 349000,
    'rating': 4.8,
    'sold_count': 12,
    'stock': 5,
    'is_favorite': false,
    'status': 'active',
    'shop': <String, dynamic>{
      'id': 'shop-1',
      'name': 'Lume Tech',
      'rating': 4.9,
      'owner': <String, dynamic>{'id': 'user-1', 'username': 'demo'},
    },
  };

  ApiClient client(FakeHttpAdapter adapter) {
    final dio = Dio()..httpClientAdapter = adapter;
    final refresh = Dio()..httpClientAdapter = adapter;
    return ApiClient(
      tokenStorage: MemoryTokenStorage(accessToken: 'token'),
      dio: dio,
      refreshDio: refresh,
      baseUrl: 'https://example.test/api/v1',
    );
  }

  test(
    'shop repository sends server search/category and parses cursor products',
    () async {
      final adapter = FakeHttpAdapter(
        (options) => FakeHttpResponse(200, {
          'success': true,
          'data': [productJson],
          'meta': {'next_cursor': 'next', 'has_more': true},
        }),
      );
      final page = await ShopRepositoryImpl(client(adapter)).getProducts(
        const ProductQuery(search: 'tai nghe', categoryId: 'cong-nghe'),
      );
      expect(page.items.single.price, 289000);
      expect(page.items.single.seller?.ownerUserId, 'user-1');
      expect(page.meta.nextCursor, 'next');
      expect(adapter.requests.single.queryParameters['q'], 'tai nghe');
    },
  );

  test('cart repository parses server totals and persistent item id', () async {
    final adapter = FakeHttpAdapter(
      (_) => FakeHttpResponse(200, {
        'success': true,
        'data': {
          'id': 'cart-1',
          'items': [
            {'id': 'item-1', 'quantity': 2, 'product': productJson},
          ],
          'item_count': 2,
          'subtotal': 578000,
        },
      }),
    );
    final cart = await CartRepositoryImpl(client(adapter)).getCart();
    expect(cart.items.single.id, 'item-1');
    expect(cart.itemCount, 2);
    expect(cart.subtotal, 578000);
  });

  test('cart controller rolls optimistic add back when API fails', () async {
    final controller = CartController(_FailingCartRepository());
    await controller.addProduct(Product.fromJson(productJson));
    expect(controller.items, isEmpty);
    expect(controller.error, isNotNull);
  });
}

class _FailingCartRepository implements CartRepository {
  @override
  Future<CartSnapshot> addItem(String productId, int quantity) =>
      Future.error(Exception('offline'));
  @override
  Future<CartSnapshot> getCart() async =>
      const CartSnapshot(items: <CartItem>[], itemCount: 0, subtotal: 0);
  @override
  Future<CartSnapshot> removeItem(String itemId) =>
      Future.error(Exception('offline'));
  @override
  Future<CartSnapshot> updateQuantity(String itemId, int quantity) =>
      Future.error(Exception('offline'));
}
