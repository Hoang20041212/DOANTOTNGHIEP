import 'product.dart';

class CartItem {
  CartItem({
    this.id = '',
    required this.product,
    this.quantity = 1,
    this.isSelected = true,
    this.isAvailable = true,
  });

  final String id;
  final Product product;
  int quantity;
  bool isSelected;
  final bool isAvailable;

  int get lineTotal => product.price * quantity;

  factory CartItem.fromJson(Map<String, dynamic> json) => CartItem(
    id: json['id']?.toString() ?? '',
    product: Product.fromJson(
      Map<String, dynamic>.from(json['product'] as Map),
    ),
    quantity: (json['quantity'] as num?)?.toInt() ?? 1,
    isAvailable: json['is_available'] != false,
  );
}
