/// Minimal authenticated-user projection returned after sign-in.
///
/// [id] is the canonical User id, never an authentication-specific id.
class AuthUser {
  const AuthUser({
    required this.id,
    required this.displayName,
    required this.username,
    required this.email,
    required this.avatarUrl,
  });

  final String id;
  final String displayName;
  final String username;
  final String email;
  final String avatarUrl;

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
    id: json['id'].toString(),
    displayName: json['display_name']?.toString() ?? '',
    username: json['username']?.toString() ?? '',
    email: json['email']?.toString() ?? '',
    avatarUrl: json['avatar_url']?.toString() ?? '',
  );
}
