enum NotificationDestination {
  profile,
  post,
  conversation,
  order,
  accountStatus,
  hashtag,
  shop,
  product,
  unavailable,
}

class NotificationLink {
  const NotificationLink({
    required this.destination,
    this.targetId,
    this.fallback = 'Nội dung này không còn khả dụng.',
  });
  final NotificationDestination destination;
  final String? targetId;
  final String fallback;
}

final class NotificationDeepLinkRouter {
  const NotificationDeepLinkRouter._();

  static NotificationLink resolve({
    required String type,
    String? referenceType,
    String? referenceId,
    Map<String, dynamic> data = const {},
    Map<String, dynamic> deepLink = const {},
  }) {
    final route = deepLink['route']?.toString();
    final fallback =
        deepLink['fallback']?.toString() ?? 'Nội dung này không còn khả dụng.';
    final orderId = data['order_id']?.toString();
    final targetId =
        deepLink['target_id']?.toString() ??
        (referenceType == 'payment' ? orderId : referenceId);
    final destination = switch (route ?? referenceType) {
      'profile' || 'user' => NotificationDestination.profile,
      'post' => NotificationDestination.post,
      'conversation' => NotificationDestination.conversation,
      'order' || 'payment' => NotificationDestination.order,
      'account_status' ||
      'moderation_status' => NotificationDestination.accountStatus,
      'hashtag' => NotificationDestination.hashtag,
      'shop' => NotificationDestination.shop,
      'product' => NotificationDestination.product,
      _ when type.startsWith('account_') || type == 'content_removed' =>
        NotificationDestination.accountStatus,
      _ => NotificationDestination.unavailable,
    };
    return NotificationLink(
      destination: destination,
      targetId: targetId,
      fallback: fallback,
    );
  }
}
