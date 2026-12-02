import '../../core/api/api_client.dart';
import '../../core/repositories/commerce_repositories.dart';
import '../../models/commerce.dart';
import '../../models/payment.dart';

Map<String, dynamic> _map(Object? value) =>
    Map<String, dynamic>.from(value as Map);

class CartRepositoryImpl implements CartRepository {
  CartRepositoryImpl(this._client);
  final ApiClient _client;
  @override
  Future<CartSnapshot> getCart() async => (await _client.get<CartSnapshot>(
    '/cart',
    decoder: (json) => CartSnapshot.fromJson(_map(json)),
  )).data;
  @override
  Future<CartSnapshot> addItem(String productId, int quantity) async =>
      (await _client.post<CartSnapshot>(
        '/cart/items',
        data: {'product_id': productId, 'quantity': quantity},
        decoder: (json) => CartSnapshot.fromJson(_map(json)),
      )).data;
  @override
  Future<CartSnapshot> updateQuantity(String itemId, int quantity) async =>
      (await _client.patch<CartSnapshot>(
        '/cart/items/$itemId',
        data: {'quantity': quantity},
        decoder: (json) => CartSnapshot.fromJson(_map(json)),
      )).data;
  @override
  Future<CartSnapshot> removeItem(String itemId) async =>
      (await _client.deleteDecoded<CartSnapshot>(
        '/cart/items/$itemId',
        decoder: (json) => CartSnapshot.fromJson(_map(json)),
      )).data;
}

class AddressRepositoryImpl implements AddressRepository {
  AddressRepositoryImpl(this._client);
  final ApiClient _client;
  @override
  Future<List<Address>> getAddresses() async =>
      (await _client.get<List<Address>>(
        '/addresses',
        decoder: (json) =>
            (json as List).map((e) => Address.fromJson(_map(e))).toList(),
      )).data;
  @override
  Future<Address> createAddress(AddressInput input) async =>
      (await _client.post<Address>(
        '/addresses',
        data: input.toJson(),
        decoder: (json) => Address.fromJson(_map(json)),
      )).data;
  @override
  Future<Address> updateAddress(String id, AddressInput input) async =>
      (await _client.patch<Address>(
        '/addresses/$id',
        data: input.toJson(),
        decoder: (json) => Address.fromJson(_map(json)),
      )).data;
  @override
  Future<void> deleteAddress(String id) => _client.delete('/addresses/$id');
}

class OrderRepositoryImpl
    implements
        OrderRepository,
        SellerOrderRepository,
        CheckoutQuoteRepository,
        ShipmentRepository,
        OrderPaymentRetryRepository {
  OrderRepositoryImpl(this._client);
  final ApiClient _client;
  @override
  Future<CommerceOrder> createOrder({
    required String addressId,
    required String shippingMethod,
    required String paymentMethod,
    required List<String> cartItemIds,
    String? voucherCode,
  }) async => (await _client.post<CommerceOrder>(
    '/orders',
    data: {
      'address_id': addressId,
      'shipping_method': shippingMethod,
      'payment_method': paymentMethod,
      'cart_item_ids': cartItemIds,
      if (voucherCode != null && voucherCode.isNotEmpty)
        'voucher_code': voucherCode,
    },
    decoder: (json) => CommerceOrder.fromJson(_map(json)),
  )).data;
  @override
  Future<CheckoutQuote> quoteCheckout({
    required String addressId,
    required List<String> cartItemIds,
    String? voucherCode,
  }) async => (await _client.post<CheckoutQuote>(
    '/checkout/quote',
    data: {
      'address_id': addressId,
      'cart_item_ids': cartItemIds,
      if (voucherCode != null && voucherCode.isNotEmpty)
        'voucher_code': voucherCode,
    },
    decoder: (json) => CheckoutQuote.fromJson(_map(json)),
  )).data;
  @override
  Future<Shipment> getTracking(String orderId) async =>
      (await _client.get<Shipment>(
        '/orders/$orderId/tracking',
        decoder: (json) => Shipment.fromJson(_map(json)),
      )).data;
  @override
  Future<Shipment> createShipment(String orderId) async =>
      (await _client.post<Shipment>(
        '/seller/orders/$orderId/shipment',
        data: const {},
        decoder: (json) => Shipment.fromJson(_map(json)),
      )).data;
  @override
  Future<Payment> retryPayment(String orderId, String provider) async =>
      (await _client.post<Payment>(
        '/orders/$orderId/retry-payment',
        data: {'provider': provider},
        decoder: (json) => Payment.fromJson(_map(json)),
      )).data;
  @override
  Future<List<CommerceOrder>> getOrders({String? status, int page = 1}) async =>
      (await _client.get<List<CommerceOrder>>(
        '/orders',
        query: {'status': ?status, 'page': page},
        decoder: (json) =>
            (json as List).map((e) => CommerceOrder.fromJson(_map(e))).toList(),
      )).data;
  @override
  Future<CommerceOrder> getOrder(String id) async =>
      (await _client.get<CommerceOrder>(
        '/orders/$id',
        decoder: (json) => CommerceOrder.fromJson(_map(json)),
      )).data;
  @override
  Future<CommerceOrder> cancelOrder(String id) async =>
      (await _client.post<CommerceOrder>(
        '/orders/$id/cancel',
        data: const {},
        decoder: (json) => CommerceOrder.fromJson(_map(json)),
      )).data;
  @override
  Future<List<CommerceOrder>> getSellerOrders({
    String? status,
    int page = 1,
  }) async => (await _client.get<List<CommerceOrder>>(
    '/seller/orders',
    query: {'status': ?status, 'page': page},
    decoder: (json) =>
        (json as List).map((e) => CommerceOrder.fromJson(_map(e))).toList(),
  )).data;
  @override
  Future<CommerceOrder> getSellerOrder(String id) async =>
      (await _client.get<CommerceOrder>(
        '/seller/orders/$id',
        decoder: (json) => CommerceOrder.fromJson(_map(json)),
      )).data;
  @override
  Future<CommerceOrder> updateSellerOrderStatus(
    String id,
    String status, {
    String? reason,
  }) async => (await _client.patch<CommerceOrder>(
    '/seller/orders/$id/status',
    data: {'status': status, 'reason': ?reason},
    decoder: (json) => CommerceOrder.fromJson(_map(json)),
  )).data;
}
