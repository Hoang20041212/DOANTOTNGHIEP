import 'payment.dart';

class ShippingOption {
  const ShippingOption({
    required this.serviceCode,
    required this.name,
    required this.totalFee,
    required this.estimatedDays,
    required this.totalAmount,
  });
  final String serviceCode, name, estimatedDays;
  final int totalFee, totalAmount;
  factory ShippingOption.fromJson(Map<String, dynamic> json) => ShippingOption(
    serviceCode: json['service_code'].toString(),
    name: json['name'].toString(),
    totalFee: (json['total_fee'] as num).toInt(),
    estimatedDays: json['estimated_days']?.toString() ?? '',
    totalAmount: (json['total_amount'] as num).toInt(),
  );
}

class CheckoutQuote {
  const CheckoutQuote({
    required this.subtotal,
    required this.discountAmount,
    required this.voucherCode,
    required this.shippingOptions,
  });
  final int subtotal, discountAmount;
  final String? voucherCode;
  final List<ShippingOption> shippingOptions;
  factory CheckoutQuote.fromJson(Map<String, dynamic> json) => CheckoutQuote(
    subtotal: (json['subtotal'] as num).toInt(),
    discountAmount: (json['discount_amount'] as num).toInt(),
    voucherCode: json['voucher_code']?.toString(),
    shippingOptions: (json['shipping_options'] as List? ?? const [])
        .map(
          (e) => ShippingOption.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList(),
  );
}

class Shipment {
  const Shipment({
    required this.id,
    required this.provider,
    required this.serviceCode,
    required this.trackingCode,
    required this.shippingFee,
    required this.status,
    this.estimatedDelivery,
    this.shippedAt,
    this.deliveredAt,
  });
  final String id, provider, serviceCode, trackingCode, status;
  final int shippingFee;
  final DateTime? estimatedDelivery, shippedAt, deliveredAt;
  factory Shipment.fromJson(Map<String, dynamic> json) => Shipment(
    id: json['id'].toString(),
    provider: json['provider'].toString(),
    serviceCode: json['service_code'].toString(),
    trackingCode: json['tracking_code'].toString(),
    shippingFee: (json['shipping_fee'] as num?)?.toInt() ?? 0,
    status: json['status'].toString(),
    estimatedDelivery: DateTime.tryParse(
      json['estimated_delivery']?.toString() ?? '',
    ),
    shippedAt: DateTime.tryParse(json['shipped_at']?.toString() ?? ''),
    deliveredAt: DateTime.tryParse(json['delivered_at']?.toString() ?? ''),
  );
}

class Address {
  const Address({
    required this.id,
    required this.receiverName,
    required this.phone,
    required this.province,
    required this.district,
    required this.ward,
    required this.addressLine,
    required this.isDefault,
  });
  final String id, receiverName, phone, province, district, ward, addressLine;
  final bool isDefault;
  factory Address.fromJson(Map<String, dynamic> json) => Address(
    id: json['id'].toString(),
    receiverName: json['receiver_name'].toString(),
    phone: json['phone'].toString(),
    province: json['province'].toString(),
    district: json['district'].toString(),
    ward: json['ward'].toString(),
    addressLine: json['address_line'].toString(),
    isDefault: json['is_default'] == true,
  );
}

class AddressInput {
  const AddressInput({
    required this.receiverName,
    required this.phone,
    required this.province,
    required this.district,
    required this.ward,
    required this.addressLine,
    this.isDefault = false,
  });
  final String receiverName, phone, province, district, ward, addressLine;
  final bool isDefault;
  Map<String, dynamic> toJson() => {
    'receiver_name': receiverName,
    'phone': phone,
    'province': province,
    'district': district,
    'ward': ward,
    'address_line': addressLine,
    'is_default': isDefault,
  };
}

class OrderItemSnapshot {
  const OrderItemSnapshot({
    required this.productName,
    required this.productImage,
    required this.unitPrice,
    required this.quantity,
    required this.totalPrice,
  });
  final String productName, productImage;
  final int unitPrice, quantity, totalPrice;
  factory OrderItemSnapshot.fromJson(Map<String, dynamic> json) =>
      OrderItemSnapshot(
        productName: json['product_name'].toString(),
        productImage: json['product_image']?.toString() ?? '',
        unitPrice: (json['unit_price'] as num).toInt(),
        quantity: (json['quantity'] as num).toInt(),
        totalPrice: (json['total_price'] as num).toInt(),
      );
}

class CommerceOrder {
  const CommerceOrder({
    required this.id,
    required this.orderCode,
    required this.status,
    required this.subtotal,
    required this.shippingFee,
    required this.discountAmount,
    required this.totalAmount,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.itemCount,
    required this.address,
    required this.items,
    required this.createdAt,
    this.payment,
    this.checkoutGroupId,
    this.shipment,
  });
  final String id, orderCode, status, paymentMethod, paymentStatus;
  final int subtotal, shippingFee, discountAmount, totalAmount, itemCount;
  final Map<String, dynamic> address;
  final List<OrderItemSnapshot> items;
  final DateTime? createdAt;
  final Payment? payment;
  final String? checkoutGroupId;
  final Shipment? shipment;
  factory CommerceOrder.fromJson(Map<String, dynamic> json) => CommerceOrder(
    id: json['id'].toString(),
    orderCode: json['order_code'].toString(),
    status: json['status'].toString(),
    subtotal: (json['subtotal'] as num).toInt(),
    shippingFee: (json['shipping_fee'] as num).toInt(),
    discountAmount: (json['discount_amount'] as num).toInt(),
    totalAmount: (json['total_amount'] as num).toInt(),
    paymentMethod: json['payment_method'].toString(),
    paymentStatus: json['payment_status'].toString(),
    itemCount: (json['item_count'] as num?)?.toInt() ?? 0,
    address: Map<String, dynamic>.from(
      json['shipping_address'] as Map? ?? const {},
    ),
    items: (json['items'] as List? ?? const [])
        .map(
          (e) =>
              OrderItemSnapshot.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList(),
    createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
    payment: json['payment'] is Map
        ? Payment.fromJson(Map<String, dynamic>.from(json['payment'] as Map))
        : null,
    checkoutGroupId: json['checkout_group_id']?.toString(),
    shipment: json['shipment'] is Map
        ? Shipment.fromJson(Map<String, dynamic>.from(json['shipment'] as Map))
        : null,
  );
}
