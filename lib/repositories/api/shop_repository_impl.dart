import '../../core/api/api_client.dart';
import '../../core/api/pagination_meta.dart';
import '../../core/repositories/repository_models.dart';
import '../../core/repositories/shop_repository.dart';
import '../../models/product.dart';
import '../../models/seller.dart';
import '../../models/shop_category.dart';

class ShopRepositoryImpl implements ShopRepository {
  ShopRepositoryImpl(this._client);
  final ApiClient _client;
  Map<String, dynamic> _map(Object? value) =>
      Map<String, dynamic>.from(value as Map);

  @override
  Future<List<ShopCategory>> getCategories() async =>
      (await _client.get<List<ShopCategory>>(
        '/shop/categories',
        decoder: (json) =>
            (json as List).map((e) => ShopCategory.fromJson(_map(e))).toList(),
      )).data;
  @override
  Future<PaginatedResult<Product>> getProducts(ProductQuery query) async {
    final response = await _client.get<List<Product>>(
      '/products',
      query: {
        'q': ?query.search,
        'category': ?query.categoryId,
        'shop': ?query.shopId,
        'sort': query.sort,
        'cursor': ?query.cursor,
      },
      decoder: (json) =>
          (json as List).map((e) => Product.fromJson(_map(e))).toList(),
    );
    return PaginatedResult(
      items: response.data,
      meta: response.meta ?? const PaginationMeta(hasMore: false),
    );
  }

  @override
  Future<Product> getProduct(String id) async => (await _client.get<Product>(
    '/products/$id',
    decoder: (json) => Product.fromJson(_map(json)),
  )).data;
  @override
  Future<Seller> getShop(String id) async => (await _client.get<Seller>(
    '/shops/$id',
    decoder: (json) => Seller.fromJson(_map(json)),
  )).data;
  @override
  Future<Seller> getUserShop(String userId) async => (await _client.get<Seller>(
    '/users/$userId/shop',
    decoder: (json) => Seller.fromJson(_map(json)),
  )).data;
  @override
  Future<Seller> getMyShop() async => (await _client.get<Seller>(
    '/seller/shop',
    decoder: (json) => Seller.fromJson(_map(json)),
  )).data;
  @override
  Future<Seller> createShop(ShopInput input) async =>
      (await _client.post<Seller>(
        '/shops',
        data: input.toJson(),
        decoder: (json) => Seller.fromJson(_map(json)),
      )).data;
  @override
  Future<Seller> updateShop(String id, ShopInput input) async =>
      (await _client.patch<Seller>(
        '/shops/$id',
        data: input.toJson(),
        decoder: (json) => Seller.fromJson(_map(json)),
      )).data;
  @override
  Future<PaginatedResult<Product>> getSellerProducts() async {
    final response = await _client.get<List<Product>>(
      '/seller/products',
      decoder: (json) =>
          (json as List).map((e) => Product.fromJson(_map(e))).toList(),
    );
    return PaginatedResult(
      items: response.data,
      meta: response.meta ?? const PaginationMeta(hasMore: false),
    );
  }

  @override
  Future<Product> createProduct(ProductInput input) async =>
      (await _client.post<Product>(
        '/products',
        data: input.toJson(),
        decoder: (json) => Product.fromJson(_map(json)),
      )).data;
  @override
  Future<Product> updateProduct(String id, ProductInput input) async =>
      (await _client.patch<Product>(
        '/products/$id',
        data: input.toJson(),
        decoder: (json) => Product.fromJson(_map(json)),
      )).data;
  @override
  Future<void> deleteProduct(String id) => _client.delete('/products/$id');
  @override
  Future<PaginatedResult<Product>> getShopProducts(
    String id,
    ProductQuery query,
  ) => getProducts(
    ProductQuery(
      cursor: query.cursor,
      categoryId: query.categoryId,
      shopId: id,
      search: query.search,
      sort: query.sort,
    ),
  );
  @override
  Future<void> favoriteProduct(String id) async {
    await _client.post<Object?>(
      '/products/$id/favorite',
      data: const {},
      decoder: (json) => json,
    );
  }

  @override
  Future<void> unfavoriteProduct(String id) =>
      _client.delete('/products/$id/favorite');
}
