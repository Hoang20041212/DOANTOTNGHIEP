class ShopCategory {
  const ShopCategory({
    required this.id,
    required this.name,
    this.slug,
    this.icon,
  });

  final String id;
  final String name;
  final String? slug;
  final String? icon;

  factory ShopCategory.fromJson(Map<String, dynamic> json) => ShopCategory(
    id: json['id'].toString(),
    name: json['name'].toString(),
    slug: json['slug']?.toString(),
    icon: json['icon']?.toString(),
  );
}
