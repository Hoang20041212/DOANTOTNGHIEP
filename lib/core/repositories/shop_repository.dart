import '../../models/product.dart';
import '../../models/shop_category.dart';
import '../../models/seller.dart';
import 'repository_models.dart';

abstract interface class ShopRepository {
  Future<List<ShopCategory>> getCategories();
  Future<PaginatedResult<Product>> getProducts(ProductQuery query);
  Future<Product> getProduct(String id);
  Future<Seller> getShop(String id);
  Future<Seller> getUserShop(String userId);
  Future<Seller> getMyShop();
  Future<Seller> createShop(ShopInput input);
  Future<Seller> updateShop(String id, ShopInput input);
  Future<PaginatedResult<Product>> getSellerProducts();
  Future<Product> createProduct(ProductInput input);
  Future<Product> updateProduct(String id, ProductInput input);
  Future<void> deleteProduct(String id);
  Future<PaginatedResult<Product>> getShopProducts(
    String id,
    ProductQuery query,
  );
  Future<void> favoriteProduct(String id);
  Future<void> unfavoriteProduct(String id);
}

class ShopInput {
  const ShopInput({
    required this.name,
    this.description,
    this.logoUrl,
    this.coverUrl,
    this.phone,
    this.address,
    this.status,
  });
  final String name;
  final String? description, logoUrl, coverUrl, phone, address, status;
  Map<String, dynamic> toJson() => {
    'name': name,
    'description': ?description,
    'logo_url': ?logoUrl,
    'cover_url': ?coverUrl,
    'phone': ?phone,
    'address': ?address,
    'status': ?status,
  };
}

class ProductInput {
  const ProductInput({
    required this.categoryId,
    required this.name,
    required this.price,
    required this.stock,
    this.description,
    this.originalPrice,
    this.status = 'draft',
    this.mediaIds = const [],
    this.primaryMediaId,
  });
  final String categoryId, name, status;
  final String? description, primaryMediaId;
  final int price, stock;
  final int? originalPrice;
  final List<String> mediaIds;
  Map<String, dynamic> toJson() => {
    'category_id': categoryId,
    'name': name,
    'description': ?description,
    'price': price,
    'original_price': ?originalPrice,
    'stock': stock,
    'status': status,
    'media_ids': mediaIds,
    'primary_media_id': ?primaryMediaId,
  };
}
