import '../../models/cart_item.dart';
import '../../models/commerce.dart';
import '../../models/payment.dart';

class CartSnapshot {
  const CartSnapshot({
    required this.items,
    required this.itemCount,
    required this.subtotal,
  });
  final List<CartItem> items;
  final int itemCount, subtotal;
  factory CartSnapshot.fromJson(Map<String, dynamic> json) => CartSnapshot(
    items: (json['items'] as List? ?? const [])
        .map((e) => CartItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
    itemCount: (json['item_count'] as num?)?.toInt() ?? 0,
    subtotal: (json['subtotal'] as num?)?.toInt() ?? 0,
  );
}

abstract interface class CartRepository {
  Future<CartSnapshot> getCart();
  Future<CartSnapshot> addItem(String productId, int quantity);
  Future<CartSnapshot> updateQuantity(String itemId, int quantity);
  Future<CartSnapshot> removeItem(String itemId);
}

abstract interface class AddressRepository {
  Future<List<Address>> getAddresses();
  Future<Address> createAddress(AddressInput input);
  Future<Address> updateAddress(String id, AddressInput input);
  Future<void> deleteAddress(String id);
}

abstract interface class OrderRepository {
  Future<CommerceOrder> createOrder({
    required String addressId,
    required String shippingMethod,
    required String paymentMethod,
    required List<String> cartItemIds,
    String? voucherCode,
  });
  Future<List<CommerceOrder>> getOrders({String? status, int page = 1});
  Future<CommerceOrder> getOrder(String id);
  Future<CommerceOrder> cancelOrder(String id);
}

abstract interface class CheckoutQuoteRepository {
  Future<CheckoutQuote> quoteCheckout({
    required String addressId,
    required List<String> cartItemIds,
    String? voucherCode,
  });
}

abstract interface class ShipmentRepository {
  Future<Shipment> getTracking(String orderId);
  Future<Shipment> createShipment(String orderId);
}

abstract interface class OrderPaymentRetryRepository {
  Future<Payment> retryPayment(String orderId, String provider);
}

abstract interface class SellerOrderRepository {
  Future<List<CommerceOrder>> getSellerOrders({String? status, int page = 1});
  Future<CommerceOrder> getSellerOrder(String id);
  Future<CommerceOrder> updateSellerOrderStatus(
    String id,
    String status, {
    String? reason,
  });
}
