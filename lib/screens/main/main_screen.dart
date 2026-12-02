import 'dart:async';

import 'package:flutter/material.dart';

import '../../theme/app_spacing.dart';
import '../../core/repositories/post_repository.dart';
import '../../core/repositories/user_repository.dart';
import '../../core/repositories/media_repository.dart';
import '../../core/repositories/moment_repository.dart';
import '../../core/repositories/chat_repository.dart';
import '../../core/repositories/shop_repository.dart';
import '../../core/repositories/commerce_repositories.dart';
import '../../core/repositories/explore_repository.dart';
import '../../core/repositories/notification_repository.dart';
import '../../core/repositories/payment_repository.dart';
import '../../core/routing/profile_navigation.dart';
import '../../core/routing/notification_deep_link.dart';
import '../../core/performance/performance_probe.dart';
import '../../services/chat_realtime_service.dart';
import '../../data/auth_controller.dart';
import '../../data/cart_controller.dart';
import '../../data/feed_controller.dart';
import '../../data/profile_controller.dart';
import '../../data/moments_controller.dart';
import '../../data/explore_controller.dart';
import '../../data/notification_controller.dart';
import '../../models/app_notification.dart';
import '../../services/push_notification_service.dart';
import '../../widgets/app_logo.dart';
import '../chat/conversations_screen.dart';
import '../explore/explore_screen.dart';
import '../explore/hashtag_detail_screen.dart';
import '../home/home_screen.dart';
import '../profile/profile_screen.dart';
import '../shop/shop_screen.dart';
import '../shop/product_detail_screen.dart';
import '../shop/order_detail_screen.dart';
import '../notifications/notification_center_screen.dart';
import '../notifications/notification_status_screen.dart';
import '../home/post_detail_screen.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({
    super.key,
    this.initialIndex = 0,
    this.onDestinationSelected,
    this.onLogout,
    this.authController,
    this.userRepository,
    this.postRepository,
    this.mediaRepository,
    this.momentRepository,
    this.chatRepository,
    this.chatRealtimeService,
    this.shopRepository,
    this.cartRepository,
    this.addressRepository,
    this.orderRepository,
    this.paymentRepository,
    this.exploreRepository,
    this.profileId,
    this.onProfileSelected,
    this.notificationRepository,
    this.pushNotificationService,
    this.onShopSelected,
  });

  final int initialIndex;
  final ValueChanged<int>? onDestinationSelected;
  final VoidCallback? onLogout;
  final AuthController? authController;
  final UserRepository? userRepository;
  final PostRepository? postRepository;
  final MediaRepository? mediaRepository;
  final MomentRepository? momentRepository;
  final ChatRepository? chatRepository;
  final ChatRealtimeService? chatRealtimeService;
  final ShopRepository? shopRepository;
  final CartRepository? cartRepository;
  final AddressRepository? addressRepository;
  final OrderRepository? orderRepository;
  final PaymentRepository? paymentRepository;
  final ExploreRepository? exploreRepository;
  final String? profileId;
  final ValueChanged<String>? onProfileSelected;
  final NotificationRepository? notificationRepository;
  final PushNotificationService? pushNotificationService;
  final ValueChanged<String>? onShopSelected;

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  static const double _railBreakpoint = 900;
  static const double _extendedRailBreakpoint = 1600;

  late int _selectedIndex;
  FeedController? _feedController;
  ProfileController? _profileController;
  MomentsController? _momentsController;
  ExploreController? _exploreController;
  NotificationController? _notificationController;
  StreamSubscription<NotificationReference>? _pushSubscription;
  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex;
    final user = widget.authController?.currentUser;
    if (user != null &&
        widget.userRepository != null &&
        widget.postRepository != null) {
      _feedController = FeedController(widget.postRepository!);
      _profileController = ProfileController(
        repository: widget.userRepository,
        postRepository: widget.postRepository,
        currentUser: user,
      );
      if (widget.momentRepository != null) {
        _momentsController = MomentsController(widget.momentRepository!);
      }
    }
    if (widget.exploreRepository != null && widget.userRepository != null) {
      _exploreController = ExploreController(
        widget.exploreRepository!,
        widget.userRepository!,
        postRepository: widget.postRepository,
        shopRepository: widget.shopRepository,
      )..load();
    }
    if (widget.notificationRepository != null && user != null) {
      _notificationController = NotificationController(
        widget.notificationRepository!,
        realtime: widget.chatRealtimeService,
      )..addListener(_refresh);
      _notificationController!.initialize(user.id);
      _pushSubscription = widget.pushNotificationService?.opened.listen(
        _openPushReference,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) => _preparePush());
    }
    _screens = _createScreens();
  }

  @override
  void didUpdateWidget(covariant MainScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialIndex != widget.initialIndex) {
      _selectedIndex = widget.initialIndex;
    }
    if (oldWidget.profileId != widget.profileId) {
      _screens[4] = _profileScreen();
    }
  }

  @override
  void dispose() {
    _feedController?.dispose();
    _profileController?.dispose();
    _momentsController?.dispose();
    _exploreController?.dispose();
    _pushSubscription?.cancel();
    _notificationController
      ?..removeListener(_refresh)
      ..dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _preparePush() async {
    final service = widget.pushNotificationService;
    if (service == null) return;
    await service.prepare();
    if (!mounted || !service.shouldOfferInitialPrompt) return;
    final allow = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey('push-permission-explainer'),
        title: const Text('Bật thông báo'),
        content: const Text(
          'Bật thông báo để nhận tin nhắn, tương tác và cập nhật đơn hàng.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Để sau'),
          ),
          FilledButton(
            key: const ValueKey('allow-push-permission'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Cho phép'),
          ),
        ],
      ),
    );
    if (allow == true) {
      await service.requestPermission();
    } else {
      await service.deferInitialPrompt();
    }
  }

  static const _destinations = <_AppDestination>[
    _AppDestination('Trang chủ', Icons.home_outlined, Icons.home_rounded),
    _AppDestination('Khám phá', Icons.explore_outlined, Icons.explore_rounded),
    _AppDestination(
      'Shop',
      Icons.storefront_outlined,
      Icons.storefront_rounded,
    ),
    _AppDestination(
      'Tin nhắn',
      Icons.chat_bubble_outline_rounded,
      Icons.chat_bubble_rounded,
    ),
    _AppDestination('Cá nhân', Icons.person_outline, Icons.person_rounded),
  ];

  void _selectPage(int index) {
    if (index == _selectedIndex) return;
    final onDestinationSelected = widget.onDestinationSelected;
    if (onDestinationSelected != null) {
      onDestinationSelected(index);
      return;
    }
    setState(() => _selectedIndex = index);
  }

  List<Widget> _createScreens() => <Widget>[
    HomeScreen(
      controller: _feedController,
      profileController: _profileController,
      currentUserId: widget.authController?.currentUser?.id,
      mediaRepository: widget.mediaRepository,
      momentsController: _momentsController,
      onOpenProfile: _openProfile,
      onOpenNotifications: _openNotifications,
      notificationCount: _notificationController?.unreadCount ?? 0,
      exploreController: _exploreController,
      shopRepository: widget.shopRepository,
      onOpenProduct: (product) => _openProduct(product.id),
      onOpenTrend: _openTrend,
      onOpenShop: () => _selectPage(2),
      chatRepository: widget.chatRepository,
      onSearch: () => _selectPage(1),
    ),
    ExploreScreen(
      controller: _exploreController,
      onOpenProfile: _openProfile,
      onOpenProduct: _openProduct,
      onOpenShop: widget.onShopSelected,
    ),
    ShopScreen(
      onOpenProfile: _openProfile,
      repository: widget.shopRepository,
      mediaRepository: widget.mediaRepository,
      cartRepository: widget.cartRepository,
      addressRepository: widget.addressRepository,
      orderRepository: widget.orderRepository,
      paymentRepository: widget.paymentRepository,
    ),
    ConversationsScreen(
      repository: widget.chatRepository,
      realtime: widget.chatRealtimeService,
      mediaRepository: widget.mediaRepository,
      currentUserId: widget.authController?.currentUser?.id,
      onOpenProfile: _openProfile,
      onOpenPost: _openPost,
    ),
    _profileScreen(),
  ];

  Widget _profileScreen() => ProfileScreen(
    profileId: widget.profileId,
    controller: _profileController,
    mediaRepository: widget.mediaRepository,
    shopRepository: widget.shopRepository,
    onViewShop: () => _selectPage(2),
    onOpenProduct: (product) => _openProduct(product.id),
    notificationRepository: widget.notificationRepository,
    pushNotificationService: widget.pushNotificationService,
    onOpenPost: _openPost,
    onLogout: widget.onLogout,
    authController: widget.authController,
    onHome: () => _selectPage(0),
  );

  void _openProfile(String userId) {
    final controller = _profileController;
    if (controller == null || userId.isEmpty) {
      widget.onProfileSelected?.call(userId);
      return;
    }
    ProfileNavigation.open(context, userId: userId, controller: controller);
  }

  void _openPost(String postId) {
    final repository = widget.postRepository;
    if (repository == null || postId.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PostDetailScreen(
          repository: repository,
          postId: postId,
          onOpenProfile: _openProfile,
          onOpenHashtag: _openHashtag,
        ),
      ),
    );
  }

  void _openTrend(String topic) {
    _selectPage(1);
    _exploreController?.search('#$topic');
  }

  void _openHashtag(String name) {
    final controller = _exploreController;
    if (controller == null || name.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HashtagDetailScreen(
          name: name,
          controller: controller,
          onOpenProfile: _openProfile,
          onOpenHashtag: _openHashtag,
        ),
      ),
    );
  }

  Future<void> _openProduct(String productId) async {
    final shopRepository = widget.shopRepository;
    final cartRepository = widget.cartRepository;
    if (shopRepository == null || cartRepository == null) return;
    final product = await shopRepository.getProduct(productId);
    final seller = product.seller;
    if (seller == null || !mounted) return;
    final cartController = CartController(cartRepository);
    await cartController.load();
    if (!mounted) {
      cartController.dispose();
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => ProductDetailScreen(
          product: product,
          seller: seller,
          cartController: cartController,
          isFollowing: false,
          onFollow: () => widget.userRepository?.follow(seller.ownerUserId),
          onSellerProfile: () => _openProfile(seller.ownerUserId),
          repository: shopRepository,
          addressRepository: widget.addressRepository,
          orderRepository: widget.orderRepository,
        ),
      ),
    );
    cartController.dispose();
  }

  Future<void> _openNotifications() async {
    final controller = _notificationController;
    if (controller == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => NotificationCenterScreen(
          controller: controller,
          onOpen: _openNotification,
        ),
      ),
    );
  }

  void _openNotification(AppNotification item) {
    Navigator.of(context).pop();
    _openReference(
      NotificationReference(
        type: item.type,
        referenceType: item.referenceType,
        referenceId: item.referenceId,
        data: {...item.data, '_deep_link': item.deepLink, '_body': item.body},
      ),
    );
  }

  void _openPushReference(NotificationReference reference) {
    if (mounted) _openReference(reference);
  }

  void _openReference(NotificationReference reference) {
    final deepLink = reference.data['_deep_link'] is Map
        ? Map<String, dynamic>.from(reference.data['_deep_link'] as Map)
        : const <String, dynamic>{};
    final link = NotificationDeepLinkRouter.resolve(
      type: reference.type,
      referenceType: reference.referenceType,
      referenceId: reference.referenceId,
      data: reference.data,
      deepLink: deepLink,
    );
    final id = link.targetId;
    switch (link.destination) {
      case NotificationDestination.profile:
        if (id == null || id.isEmpty) return;
        _openProfile(id);
      case NotificationDestination.post:
        if (id == null || id.isEmpty) return;
        _openPost(id);
      case NotificationDestination.conversation:
        if (id == null || id.isEmpty) return;
        if (widget.chatRepository != null &&
            widget.chatRealtimeService != null &&
            widget.mediaRepository != null &&
            widget.authController?.currentUser != null) {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => ConversationsScreen(
                repository: widget.chatRepository,
                realtime: widget.chatRealtimeService,
                mediaRepository: widget.mediaRepository,
                currentUserId: widget.authController!.currentUser!.id,
                onOpenProfile: _openProfile,
                onOpenPost: _openPost,
                initialConversationId: id,
              ),
            ),
          );
        }
      case NotificationDestination.order:
        if (id == null || id.isEmpty) return;
        final repository = widget.orderRepository;
        if (repository != null) {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  OrderDetailScreen(repository: repository, orderId: id),
            ),
          );
        }
      case NotificationDestination.accountStatus:
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => NotificationStatusScreen(
              title: 'Trạng thái tài khoản',
              message: reference.data['_body']?.toString() ?? link.fallback,
            ),
          ),
        );
      case NotificationDestination.hashtag:
        if (id != null && id.isNotEmpty) _openHashtag(id);
      case NotificationDestination.shop:
        _selectPage(2);
      case NotificationDestination.product:
        if (id != null && id.isNotEmpty) _openProduct(id);
      case NotificationDestination.unavailable:
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => NotificationStatusScreen(
              title: 'Thông báo',
              message: link.fallback,
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    PerformanceProbe.markBuild('MainScreen');
    return LayoutBuilder(
      builder: (context, constraints) {
        final useRail = constraints.maxWidth >= _railBreakpoint;
        final extendRail = constraints.maxWidth >= _extendedRailBreakpoint;

        return Scaffold(
          body: Row(
            children: [
              if (useRail)
                SafeArea(
                  child: NavigationRail(
                    extended: extendRail,
                    minWidth: 76,
                    minExtendedWidth: 204,
                    selectedIndex: _selectedIndex,
                    onDestinationSelected: _selectPage,
                    groupAlignment: -.72,
                    leading: Padding(
                      padding: const EdgeInsets.only(
                        top: AppSpacing.sm,
                        bottom: AppSpacing.xl,
                      ),
                      child: AppLogo(compact: !extendRail),
                    ),
                    destinations: _destinations
                        .map(
                          (item) => NavigationRailDestination(
                            icon: Tooltip(
                              message: item.label,
                              child: Icon(item.icon),
                            ),
                            selectedIcon: Icon(item.selectedIcon),
                            label: Text(item.label),
                          ),
                        )
                        .toList(),
                  ),
                ),
              Expanded(
                child: IndexedStack(index: _selectedIndex, children: _screens),
              ),
            ],
          ),
          bottomNavigationBar: useRail
              ? null
              : SafeArea(
                  top: false,
                  child: NavigationBar(
                    selectedIndex: _selectedIndex,
                    onDestinationSelected: _selectPage,
                    destinations: _destinations
                        .map(
                          (item) => NavigationDestination(
                            icon: Icon(item.icon),
                            selectedIcon: Icon(item.selectedIcon),
                            label: item.label,
                          ),
                        )
                        .toList(),
                  ),
                ),
        );
      },
    );
  }
}

class _AppDestination {
  const _AppDestination(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}
