import 'seller.dart';

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.description,
    required this.imageUrl,
    required this.images,
    required this.price,
    required this.rating,
    required this.soldCount,
    required this.category,
    required this.sellerId,
    this.categoryId = '',
    this.mediaIds = const [],
    this.originalPrice,
    this.isFeatured = false,
    this.isTrending = false,
    this.badge,
    this.stock = 0,
    this.isFavorite = false,
    this.status = 'active',
    this.seller,
  });

  final String id;
  final String name;
  final String description;
  final String imageUrl;
  final List<String> images;
  final int price;
  final int? originalPrice;
  final double rating;
  final int soldCount;
  final String category;
  final String categoryId;
  final List<String> mediaIds;
  final String sellerId;
  final bool isFeatured;
  final bool isTrending;
  final String? badge;
  final int stock;
  final bool isFavorite;
  final String status;
  final Seller? seller;

  factory Product.fromJson(Map<String, dynamic> json) {
    final media = (json['media'] as List? ?? const [])
        .map(
          (item) =>
              Map<String, dynamic>.from(item as Map)['url']?.toString() ?? '',
        )
        .where((url) => url.isNotEmpty)
        .toList(growable: false);
    final mediaIds = (json['media'] as List? ?? const [])
        .map(
          (item) =>
              Map<String, dynamic>.from(item as Map)['id']?.toString() ?? '',
        )
        .where((id) => id.isNotEmpty)
        .toList(growable: false);
    final shop = Map<String, dynamic>.from(json['shop'] as Map? ?? const {});
    final category = Map<String, dynamic>.from(
      json['category'] as Map? ?? const {},
    );
    final thumbnail =
        json['thumbnail']?.toString() ?? (media.isEmpty ? '' : media.first);
    return Product(
      id: json['id'].toString(),
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      imageUrl: thumbnail,
      images: media.isEmpty ? <String>[thumbnail] : media,
      price: (json['price'] as num?)?.toInt() ?? 0,
      originalPrice: (json['original_price'] as num?)?.toInt(),
      rating: (json['rating'] as num?)?.toDouble() ?? 0,
      soldCount: (json['sold_count'] as num?)?.toInt() ?? 0,
      category: category['name']?.toString() ?? '',
      categoryId: category['id']?.toString() ?? '',
      mediaIds: mediaIds,
      sellerId: shop['id']?.toString() ?? '',
      seller: shop.isEmpty ? null : Seller.fromJson(shop),
      stock: (json['stock'] as num?)?.toInt() ?? 0,
      isFavorite: json['is_favorite'] == true,
      status: json['status']?.toString() ?? 'active',
    );
  }

  Product copyWith({bool? isFavorite, int? stock}) => Product(
    id: id,
    name: name,
    description: description,
    imageUrl: imageUrl,
    images: images,
    price: price,
    originalPrice: originalPrice,
    rating: rating,
    soldCount: soldCount,
    category: category,
    categoryId: categoryId,
    mediaIds: mediaIds,
    sellerId: sellerId,
    isFeatured: isFeatured,
    isTrending: isTrending,
    badge: badge,
    stock: stock ?? this.stock,
    isFavorite: isFavorite ?? this.isFavorite,
    status: status,
    seller: seller,
  );

  int? get discountPercent {
    final oldPrice = originalPrice;
    if (oldPrice == null || oldPrice <= price) return null;
    return ((oldPrice - price) * 100 / oldPrice).round();
  }

  bool matches(String keyword) {
    final normalized = keyword.trim().toLowerCase();
    if (normalized.isEmpty) return true;
    return '$name $description $category'.toLowerCase().contains(normalized);
  }
}
