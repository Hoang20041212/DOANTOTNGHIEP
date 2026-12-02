/// A directed relationship between two canonical users.
///
/// Whether the signed-in user follows someone is derived from this relation;
/// it is not persisted on [User].
class Follow {
  const Follow({
    required this.followerId,
    required this.followingId,
    required this.createdAt,
  });

  final String followerId;
  final String followingId;
  final DateTime createdAt;
}
