import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:social_commerce_app/core/api/pagination_meta.dart';
import 'package:social_commerce_app/core/repositories/repository_models.dart';
import 'package:social_commerce_app/core/repositories/shop_repository.dart';
import 'package:social_commerce_app/models/product.dart';
import 'package:social_commerce_app/models/seller.dart';
import 'package:social_commerce_app/models/shop_category.dart';
import 'package:social_commerce_app/models/user_profile.dart';
import 'package:social_commerce_app/widgets/profile/profile_shop_grid.dart';

void main() {
  testWidgets('Profile Shop resolves the viewed User.id through the API', (
    tester,
  ) async {
    final repository = _ShopRepository();
    const profile = UserProfile(
      id: 'viewed-user',
      displayName: 'Viewed',
      username: 'viewed',
      avatarUrl: '',
      coverUrl: '',
      bio: '',
      location: '',
      website: '',
      followersCount: 0,
      followingCount: 0,
      posts: [],
      media: [],
      productIds: [],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProfileShopGrid(
            profile: profile,
            repository: repository,
            onViewShop: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(repository.requestedUserId, 'viewed-user');
    expect(repository.requestedShopId, 'viewed-shop');
    expect(find.text('API product'), findsOneWidget);
    expect(find.byKey(const ValueKey('profile-shop-grid')), findsOneWidget);
  });
}

class _ShopRepository implements ShopRepository {
  String? requestedUserId;
  String? requestedShopId;

  static const seller = Seller(
    id: 'viewed-shop',
    ownerUserId: 'viewed-user',
    name: 'Viewed Shop',
    handle: 'viewed',
    avatarUrl: '',
    category: '',
    rating: 5,
    isVerified: true,
  );
  static const product = Product(
    id: 'api-product',
    name: 'API product',
    description: '',
    imageUrl: '',
    images: [],
    price: 100000,
    rating: 0,
    soldCount: 0,
    category: 'Test',
    sellerId: 'viewed-shop',
    seller: seller,
    stock: 1,
  );

  @override
  Future<Seller> getUserShop(String userId) async {
    requestedUserId = userId;
    return seller;
  }

  @override
  Future<PaginatedResult<Product>> getShopProducts(
    String id,
    ProductQuery query,
  ) async {
    requestedShopId = id;
    return const PaginatedResult(
      items: [product],
      meta: PaginationMeta(hasMore: false),
    );
  }

  @override
  Future<List<ShopCategory>> getCategories() async => const [];
  @override
  Future<PaginatedResult<Product>> getProducts(ProductQuery query) =>
      getShopProducts('viewed-shop', query);
  @override
  Future<Product> getProduct(String id) async => product;
  @override
  Future<Seller> getShop(String id) async => seller;
  @override
  Future<Seller> getMyShop() async => seller;
  @override
  Future<Seller> createShop(ShopInput input) async => seller;
  @override
  Future<Seller> updateShop(String id, ShopInput input) async => seller;
  @override
  Future<PaginatedResult<Product>> getSellerProducts() =>
      getShopProducts('viewed-shop', const ProductQuery());
  @override
  Future<Product> createProduct(ProductInput input) async => product;
  @override
  Future<Product> updateProduct(String id, ProductInput input) async => product;
  @override
  Future<void> deleteProduct(String id) async {}
  @override
  Future<void> favoriteProduct(String id) async {}
  @override
  Future<void> unfavoriteProduct(String id) async {}
}
