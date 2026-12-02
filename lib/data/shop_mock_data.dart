import '../models/product.dart';
import '../models/seller.dart';
import '../models/shop_category.dart';

abstract final class ShopMockData {
  static const categories = <ShopCategory>[
    ShopCategory(id: 'all', name: 'Dành cho bạn'),
    ShopCategory(id: 'fashion', name: 'Thời trang'),
    ShopCategory(id: 'technology', name: 'Công nghệ'),
    ShopCategory(id: 'accessories', name: 'Phụ kiện'),
    ShopCategory(id: 'home', name: 'Nhà cửa'),
    ShopCategory(id: 'beauty', name: 'Làm đẹp'),
    ShopCategory(id: 'handmade', name: 'Đồ handmade'),
    ShopCategory(id: 'local', name: 'Local Brand'),
  ];

  static const sellers = <Seller>[
    Seller(
      id: 'seller_01',
      ownerUserId: 'profile_09',
      name: 'Mây Studio',
      handle: '@may.local',
      avatarUrl: 'https://i.pravatar.cc/180?img=25',
      category: 'Local Brand',
      rating: 4.9,
      isVerified: true,
    ),
    Seller(
      id: 'seller_02',
      ownerUserId: 'profile_08',
      name: 'The Local Studio',
      handle: '@thelocal.studio',
      avatarUrl: 'https://i.pravatar.cc/180?img=8',
      category: 'Thời trang',
      rating: 4.8,
      isVerified: true,
    ),
    Seller(
      id: 'seller_03',
      ownerUserId: 'profile_04',
      name: 'Nâu Ceramics',
      handle: '@nau.ceramics',
      avatarUrl: 'https://i.pravatar.cc/180?img=31',
      category: 'Đồ handmade',
      rating: 4.9,
      isVerified: true,
    ),
    Seller(
      id: 'seller_04',
      ownerUserId: 'profile_06',
      name: 'Mono Tech',
      handle: '@mono.tech',
      avatarUrl: 'https://i.pravatar.cc/180?img=13',
      category: 'Công nghệ',
      rating: 4.7,
    ),
    Seller(
      id: 'seller_05',
      ownerUserId: 'profile_03',
      name: 'Mộc Home',
      handle: '@moc.home',
      avatarUrl: 'https://i.pravatar.cc/180?img=15',
      category: 'Nhà cửa',
      rating: 4.8,
    ),
    Seller(
      id: 'seller_06',
      ownerUserId: 'profile_02',
      name: 'Bloom Lab',
      handle: '@bloom.lab',
      avatarUrl: 'https://i.pravatar.cc/180?img=47',
      category: 'Làm đẹp',
      rating: 4.8,
      isVerified: true,
    ),
    Seller(
      id: 'seller_07',
      ownerUserId: 'profile_05',
      name: 'Chạm Leather',
      handle: '@cham.leather',
      avatarUrl: 'https://i.pravatar.cc/180?img=11',
      category: 'Phụ kiện',
      rating: 4.9,
    ),
  ];

  static const products = <Product>[
    Product(
      id: 'product_01',
      name: 'Túi canvas Mây mini',
      description:
          'Túi canvas tái chế với form mềm, ngăn trong tiện dụng và quai đeo có thể điều chỉnh.',
      imageUrl:
          'https://images.unsplash.com/photo-1553062407-98eeb64c6a62?auto=format&fit=crop&w=900&q=85',
      images: [
        'https://images.unsplash.com/photo-1553062407-98eeb64c6a62?auto=format&fit=crop&w=1200&q=90',
        'https://images.unsplash.com/photo-1548036328-c9fa89d128fa?auto=format&fit=crop&w=1200&q=90',
      ],
      price: 289000,
      originalPrice: 349000,
      rating: 4.9,
      soldCount: 1280,
      category: 'Phụ kiện',
      sellerId: 'seller_01',
      isFeatured: true,
      isTrending: true,
      badge: 'Local',
    ),
    Product(
      id: 'product_02',
      name: 'Áo linen Mộc',
      description:
          'Áo linen phom rộng, thoáng nhẹ và được hoàn thiện thủ công tại Việt Nam.',
      imageUrl:
          'https://images.unsplash.com/photo-1521572163474-6864f9cf17ab?auto=format&fit=crop&w=900&q=85',
      images: [
        'https://images.unsplash.com/photo-1521572163474-6864f9cf17ab?auto=format&fit=crop&w=1200&q=90',
        'https://images.unsplash.com/photo-1503342217505-b0a15ec3261c?auto=format&fit=crop&w=1200&q=90',
      ],
      price: 459000,
      originalPrice: 529000,
      rating: 4.8,
      soldCount: 864,
      category: 'Thời trang',
      sellerId: 'seller_02',
      isFeatured: true,
      badge: 'Mới',
    ),
    Product(
      id: 'product_03',
      name: 'Đèn bàn gốm Bình Minh',
      description:
          'Đèn bàn gốm tạo hình bằng tay, ánh sáng ấm dành cho góc đọc sách.',
      imageUrl:
          'https://images.unsplash.com/photo-1507473885765-e6ed057f782c?auto=format&fit=crop&w=900&q=85',
      images: [
        'https://images.unsplash.com/photo-1507473885765-e6ed057f782c?auto=format&fit=crop&w=1200&q=90',
        'https://images.unsplash.com/photo-1513506003901-1e6a229e2d15?auto=format&fit=crop&w=1200&q=90',
      ],
      price: 690000,
      originalPrice: 790000,
      rating: 4.9,
      soldCount: 328,
      category: 'Nhà cửa',
      sellerId: 'seller_03',
      isFeatured: true,
      badge: 'Handmade',
    ),
    Product(
      id: 'product_04',
      name: 'Tai nghe Mono Buds',
      description:
          'Tai nghe không dây nhỏ gọn, âm thanh cân bằng và pin 28 giờ.',
      imageUrl:
          'https://images.unsplash.com/photo-1606220588913-b3aacb4d2f46?auto=format&fit=crop&w=900&q=85',
      images: [
        'https://images.unsplash.com/photo-1606220588913-b3aacb4d2f46?auto=format&fit=crop&w=1200&q=90',
      ],
      price: 1290000,
      originalPrice: 1590000,
      rating: 4.7,
      soldCount: 2430,
      category: 'Công nghệ',
      sellerId: 'seller_04',
      isTrending: true,
      badge: 'Hot',
    ),
    Product(
      id: 'product_05',
      name: 'Giá đỡ điện thoại Flow',
      description: 'Giá đỡ nhôm gập gọn cho bàn làm việc và những chuyến đi.',
      imageUrl:
          'https://images.unsplash.com/photo-1587033411391-5d9e51cce126?auto=format&fit=crop&w=900&q=85',
      images: [
        'https://images.unsplash.com/photo-1587033411391-5d9e51cce126?auto=format&fit=crop&w=1200&q=90',
      ],
      price: 219000,
      rating: 4.6,
      soldCount: 736,
      category: 'Công nghệ',
      sellerId: 'seller_04',
      badge: 'Freeship',
    ),
    Product(
      id: 'product_06',
      name: 'Vòng cổ bạc Dune',
      description: 'Vòng cổ bạc 925 tối giản, phù hợp để phối nhiều lớp.',
      imageUrl:
          'https://images.unsplash.com/photo-1599643478518-a784e5dc4c8f?auto=format&fit=crop&w=900&q=85',
      images: [
        'https://images.unsplash.com/photo-1599643478518-a784e5dc4c8f?auto=format&fit=crop&w=1200&q=90',
      ],
      price: 520000,
      originalPrice: 650000,
      rating: 4.8,
      soldCount: 512,
      category: 'Phụ kiện',
      sellerId: 'seller_07',
    ),
    Product(
      id: 'product_07',
      name: 'Ly gốm Nâu thủ công',
      description: 'Ly gốm men mờ nung nhiệt cao, mỗi chiếc có vân men riêng.',
      imageUrl:
          'https://images.unsplash.com/photo-1514228742587-6b1558fcca3d?auto=format&fit=crop&w=900&q=85',
      images: [
        'https://images.unsplash.com/photo-1514228742587-6b1558fcca3d?auto=format&fit=crop&w=1200&q=90',
      ],
      price: 240000,
      rating: 4.9,
      soldCount: 1100,
      category: 'Đồ handmade',
      sellerId: 'seller_03',
      isTrending: true,
      badge: 'Local',
    ),
    Product(
      id: 'product_08',
      name: 'Nến thơm Gỗ & Cam',
      description:
          'Hương cam bergamot và gỗ tuyết tùng trong hũ thủy tinh tối giản.',
      imageUrl:
          'https://images.unsplash.com/photo-1603006905003-be475563bc59?auto=format&fit=crop&w=900&q=85',
      images: [
        'https://images.unsplash.com/photo-1603006905003-be475563bc59?auto=format&fit=crop&w=1200&q=90',
      ],
      price: 195000,
      rating: 4.8,
      soldCount: 908,
      category: 'Nhà cửa',
      sellerId: 'seller_05',
      badge: 'Mới',
    ),
    Product(
      id: 'product_09',
      name: 'Serum Dew Drop',
      description: 'Serum cấp ẩm nhẹ mặt với niacinamide và hyaluronic acid.',
      imageUrl:
          'https://images.unsplash.com/photo-1620916566398-39f1143ab7be?auto=format&fit=crop&w=900&q=85',
      images: [
        'https://images.unsplash.com/photo-1620916566398-39f1143ab7be?auto=format&fit=crop&w=1200&q=90',
      ],
      price: 369000,
      originalPrice: 429000,
      rating: 4.8,
      soldCount: 1890,
      category: 'Làm đẹp',
      sellerId: 'seller_06',
      isTrending: true,
      badge: 'Hot',
    ),
    Product(
      id: 'product_10',
      name: 'Son tint Petal',
      description: 'Son tint lì mềm với sắc hồng đất dễ dùng hằng ngày.',
      imageUrl:
          'https://images.unsplash.com/photo-1586495777744-4413f21062fa?auto=format&fit=crop&w=900&q=85',
      images: [
        'https://images.unsplash.com/photo-1586495777744-4413f21062fa?auto=format&fit=crop&w=1200&q=90',
      ],
      price: 249000,
      rating: 4.7,
      soldCount: 3200,
      category: 'Làm đẹp',
      sellerId: 'seller_06',
    ),
    Product(
      id: 'product_11',
      name: 'Tote Chạm bản giới hạn',
      description: 'Túi tote in lụa số lượng giới hạn từ nghệ sĩ minh họa trẻ.',
      imageUrl:
          'https://images.unsplash.com/photo-1594223274512-ad4803739b7c?auto=format&fit=crop&w=900&q=85',
      images: [
        'https://images.unsplash.com/photo-1594223274512-ad4803739b7c?auto=format&fit=crop&w=1200&q=90',
      ],
      price: 329000,
      rating: 4.9,
      soldCount: 274,
      category: 'Local Brand',
      sellerId: 'seller_01',
      badge: 'Local',
    ),
    Product(
      id: 'product_12',
      name: 'Jacket Field màu rêu',
      description: 'Áo khoác cotton form boxy, nhiều túi và lớp lót nhẹ.',
      imageUrl:
          'https://images.unsplash.com/photo-1551028719-00167b16eac5?auto=format&fit=crop&w=900&q=85',
      images: [
        'https://images.unsplash.com/photo-1551028719-00167b16eac5?auto=format&fit=crop&w=1200&q=90',
      ],
      price: 890000,
      originalPrice: 1090000,
      rating: 4.8,
      soldCount: 443,
      category: 'Thời trang',
      sellerId: 'seller_02',
    ),
    Product(
      id: 'product_13',
      name: 'Bàn phím Mono 68',
      description: 'Bàn phím cơ 68 phím, kết nối ba chế độ và switch êm.',
      imageUrl:
          'https://images.unsplash.com/photo-1587829741301-dc798b83add3?auto=format&fit=crop&w=900&q=85',
      images: [
        'https://images.unsplash.com/photo-1587829741301-dc798b83add3?auto=format&fit=crop&w=1200&q=90',
      ],
      price: 1490000,
      originalPrice: 1790000,
      rating: 4.7,
      soldCount: 680,
      category: 'Công nghệ',
      sellerId: 'seller_04',
      badge: 'Mới',
    ),
    Product(
      id: 'product_14',
      name: 'Scrunchie linen 3 màu',
      description: 'Bộ ba dây buộc tóc linen từ vải thừa sau sản xuất.',
      imageUrl:
          'https://images.unsplash.com/photo-1583292650898-7d22cd27ca6f?auto=format&fit=crop&w=900&q=85',
      images: [
        'https://images.unsplash.com/photo-1583292650898-7d22cd27ca6f?auto=format&fit=crop&w=1200&q=90',
      ],
      price: 129000,
      rating: 4.8,
      soldCount: 990,
      category: 'Đồ handmade',
      sellerId: 'seller_02',
      badge: 'Freeship',
    ),
    Product(
      id: 'product_15',
      name: 'Giỏ cói Đan',
      description: 'Giỏ cói đan tay dùng để lưu trữ hoặc trang trí góc nhà.',
      imageUrl:
          'https://images.unsplash.com/photo-1604014237800-1c9102c219da?auto=format&fit=crop&w=900&q=85',
      images: [
        'https://images.unsplash.com/photo-1604014237800-1c9102c219da?auto=format&fit=crop&w=1200&q=90',
      ],
      price: 385000,
      rating: 4.9,
      soldCount: 358,
      category: 'Đồ handmade',
      sellerId: 'seller_05',
      badge: 'Handmade',
    ),
    Product(
      id: 'product_16',
      name: 'Xịt phòng Rừng Sau Mưa',
      description: 'Mùi hương xanh mát từ thông, rêu và một chút hổ phách.',
      imageUrl:
          'https://images.unsplash.com/photo-1608571423902-eed4a5ad8108?auto=format&fit=crop&w=900&q=85',
      images: [
        'https://images.unsplash.com/photo-1608571423902-eed4a5ad8108?auto=format&fit=crop&w=1200&q=90',
      ],
      price: 265000,
      rating: 4.7,
      soldCount: 602,
      category: 'Nhà cửa',
      sellerId: 'seller_05',
    ),
    Product(
      id: 'product_17',
      name: 'Kem chống nắng Cloud',
      description:
          'Chống nắng SPF50, kết cấu mỏng nhẹ và không để lại vệt trắng.',
      imageUrl:
          'https://images.unsplash.com/photo-1556229010-6c3f2c9ca5f8?auto=format&fit=crop&w=900&q=85',
      images: [
        'https://images.unsplash.com/photo-1556229010-6c3f2c9ca5f8?auto=format&fit=crop&w=1200&q=90',
      ],
      price: 319000,
      originalPrice: 379000,
      rating: 4.8,
      soldCount: 2140,
      category: 'Làm đẹp',
      sellerId: 'seller_06',
      badge: 'Hot',
    ),
    Product(
      id: 'product_18',
      name: 'Mũ lưỡi trai Lume Club',
      description: 'Mũ cotton thêu logo nhỏ, khóa đồng điều chỉnh phía sau.',
      imageUrl:
          'https://images.unsplash.com/photo-1588850561407-ed78c282e89b?auto=format&fit=crop&w=900&q=85',
      images: [
        'https://images.unsplash.com/photo-1588850561407-ed78c282e89b?auto=format&fit=crop&w=1200&q=90',
      ],
      price: 279000,
      rating: 4.8,
      soldCount: 720,
      category: 'Local Brand',
      sellerId: 'seller_01',
      badge: 'Local',
    ),
    Product(
      id: 'product_19',
      name: 'Ví da Gập',
      description:
          'Ví da bò thuộc thảo mộc, may tay và lên màu đẹp theo thời gian.',
      imageUrl:
          'https://images.unsplash.com/photo-1627123424574-724758594e93?auto=format&fit=crop&w=900&q=85',
      images: [
        'https://images.unsplash.com/photo-1627123424574-724758594e93?auto=format&fit=crop&w=1200&q=90',
      ],
      price: 650000,
      rating: 4.9,
      soldCount: 418,
      category: 'Phụ kiện',
      sellerId: 'seller_07',
      badge: 'Local',
    ),
    Product(
      id: 'product_20',
      name: 'Bình hoa gốm Vệt Nắng',
      description:
          'Bình gốm dáng tự do, phủ men bán mờ với những vệt màu ngẫu nhiên.',
      imageUrl:
          'https://images.unsplash.com/photo-1618220179428-22790b461013?auto=format&fit=crop&w=900&q=85',
      images: [
        'https://images.unsplash.com/photo-1618220179428-22790b461013?auto=format&fit=crop&w=1200&q=90',
      ],
      price: 480000,
      rating: 4.9,
      soldCount: 196,
      category: 'Đồ handmade',
      sellerId: 'seller_03',
      badge: 'Handmade',
    ),
  ];

  static Seller sellerById(String id) {
    return sellers.firstWhere((seller) => seller.id == id);
  }
}
