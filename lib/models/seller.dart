/// Legacy shop presentation model used by the current UI.
///
/// A seller is not a separate account type. The backend mapping is User +
/// Shop; this model remains unchanged until the Shop phase is implemented.
class Seller {
  const Seller({
    required this.id,
    required this.ownerUserId,
    required this.name,
    required this.handle,
    required this.avatarUrl,
    required this.category,
    required this.rating,
    this.isVerified = false,
    this.coverUrl = '',
    this.description = '',
    this.status = 'active',
    this.phone = '',
    this.address = '',
  });

  final String id;

  /// Canonical backend `User.id`; [id] identifies the shop/seller DTO only.
  final String ownerUserId;
  final String name;
  final String handle;
  final String avatarUrl;
  final String category;
  final double rating;
  final bool isVerified;
  final String coverUrl, description, status, phone, address;

  factory Seller.fromJson(Map<String, dynamic> json) {
    final owner = Map<String, dynamic>.from(json['owner'] as Map? ?? const {});
    return Seller(
      id: json['id']?.toString() ?? '',
      ownerUserId: owner['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      handle: owner['username']?.toString() ?? '',
      avatarUrl:
          json['logo_url']?.toString() ?? owner['avatar_url']?.toString() ?? '',
      category: '',
      rating: (json['rating'] as num?)?.toDouble() ?? 0,
      isVerified: owner['is_verified'] == true,
      coverUrl: json['cover_url']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      status: json['status']?.toString() ?? 'active',
      phone: json['phone']?.toString() ?? '',
      address: json['address']?.toString() ?? '',
    );
  }
}
