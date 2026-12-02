import '../../data/auth_controller.dart';
import 'package:flutter/material.dart';
import '../../core/repositories/notification_repository.dart';
import '../../services/push_notification_service.dart';
import 'package:go_router/go_router.dart';

import '../../core/routing/app_routes.dart';
import '../../core/routing/profile_navigation.dart';
import '../../core/performance/performance_probe.dart';
import '../../data/profile_controller.dart';
import '../../core/repositories/media_repository.dart';
import '../../core/repositories/shop_repository.dart';
import '../../models/user_profile.dart';
import '../../models/post.dart';
import '../../models/product.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/post_card.dart';
import '../../widgets/app_logo.dart';
import '../../widgets/profile/profile_about_panel.dart';
import '../../widgets/profile/profile_header.dart';
import '../../widgets/profile/profile_media_grid.dart';
import '../../widgets/profile/profile_shop_grid.dart';
import '../../widgets/profile/profile_tabs.dart';
import '../../widgets/user_avatar.dart';
import 'edit_profile_screen.dart';
import 'followers_screen.dart';
import 'settings_screen.dart';
import '../home/comments_sheet.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    this.profileId,
    this.controller,
    this.onLogout,
    this.authController,
    this.onHome,
    this.mediaRepository,
    this.shopRepository,
    this.onViewShop,
    this.onOpenProduct,
    this.notificationRepository,
    this.pushNotificationService,
    this.onOpenPost,
    this.enableMockFixtures = false,
  });

  final String? profileId;
  final ProfileController? controller;
  final VoidCallback? onLogout;
  final AuthController? authController;
  final VoidCallback? onHome;
  final MediaRepository? mediaRepository;
  final ShopRepository? shopRepository;
  final VoidCallback? onViewShop;
  final ValueChanged<Product>? onOpenProduct;
  final NotificationRepository? notificationRepository;
  final PushNotificationService? pushNotificationService;
  final ValueChanged<String>? onOpenPost;
  final bool enableMockFixtures;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final ProfileController _controller;
  late final bool _ownsController;
  ProfileTab _selectedTab = ProfileTab.posts;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? ProfileController();
    _controller.addListener(_refresh);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _controller.loadProfileWithPosts(widget.profileId);
    });
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_refresh);
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profileId != widget.profileId) {
      _controller.loadProfileWithPosts(widget.profileId);
    }
  }

  Future<void> _openEdit(UserProfile profile) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => EditProfileScreen(
          controller: _controller,
          profile: profile,
          mediaRepository: widget.mediaRepository,
        ),
      ),
    );
  }

  void _openConnections(UserProfile profile, ConnectionType type) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => FollowersScreen(
          controller: _controller,
          profileId: profile.id,
          type: type,
        ),
      ),
    );
  }

  void _openComments(UserProfile profile, Post post) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => CommentsSheet(
        post: post,
        getComments: _controller.getComments,
        addComment: (postId, content) =>
            _controller.addComment(profile.id, postId, content),
        onOpenProfile: (userId) => ProfileNavigation.open(
          context,
          userId: userId,
          controller: _controller,
        ),
      ),
    );
  }

  void _placeholder(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _goHome() {
    final onHome = widget.onHome;
    if (onHome != null) {
      onHome();
      return;
    }
    context.go(AppRoutes.home);
  }

  @override
  Widget build(BuildContext context) {
    PerformanceProbe.markBuild('ProfileScreen');
    final targetId = widget.profileId ?? _controller.currentUserId;
    final profile = _controller.profileOrNull(targetId);
    return KeyedSubtree(
      key: const ValueKey('profile-screen'),
      child: Scaffold(
        key: ValueKey('profile-screen-$targetId'),
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: Navigator.of(context).canPop()
              ? IconButton(
                  key: const ValueKey('profile-back-button'),
                  tooltip: 'Quay lại',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.arrow_back_rounded),
                )
              : null,
          titleSpacing: AppSpacing.md,
          title: const AppLogo(),
          actions: [
            IconButton.filledTonal(
              key: const ValueKey('profile-home-button'),
              tooltip: 'Trang chủ',
              onPressed: _goHome,
              icon: const Icon(Icons.home_rounded),
            ),
            const SizedBox(width: AppSpacing.md),
          ],
        ),
        body: profile == null
            ? _ProfileLoadState(
                loading: _controller.isLoading,
                message: _controller.error,
                onRetry: () => _controller.loadProfileWithPosts(targetId),
              )
            : SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final desktop = constraints.maxWidth >= 1400;
                    final compact = constraints.maxWidth < 900;
                    final content = _ProfileContent(
                      profile: profile,
                      shopRepository: widget.shopRepository,
                      controller: _controller,
                      compact: compact,
                      selectedTab: _selectedTab,
                      onTabSelected: (tab) =>
                          setState(() => _selectedTab = tab),
                      onEdit: () => _openEdit(profile),
                      onSettings: () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) => SettingsScreen(
                            onLogout: widget.onLogout,
                            notificationRepository:
                                widget.notificationRepository,
                            pushNotificationService:
                                widget.pushNotificationService,
                            onOpenPost: widget.onOpenPost,
                          ),
                        ),
                      ),
                      onFollowers: () =>
                          _openConnections(profile, ConnectionType.followers),
                      onFollowing: () =>
                          _openConnections(profile, ConnectionType.following),
                      onMessage: () => _placeholder(
                        'Cuộc trò chuyện sẽ được mở từ Chat trong bản tích hợp tiếp theo.',
                      ),
                      onViewShop: widget.onViewShop ?? () {},
                      onOpenProduct: widget.onOpenProduct,
                      onRefresh: () => _controller.refreshProfile(profile.id),
                      onLoadMore: () =>
                          _controller.loadPosts(profile.id, refresh: false),
                      onComment: (post) => _openComments(profile, post),
                      enableMockFixtures: widget.enableMockFixtures,
                    );

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 960),
                              child: content,
                            ),
                          ),
                        ),
                        if (desktop) ...[
                          const SizedBox(width: AppSpacing.lg),
                          SizedBox(
                            width: 300,
                            child: _ProfileRightSidebar(
                              profile: profile,
                              controller: _controller,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.lg),
                        ],
                      ],
                    );
                  },
                ),
              ),
      ),
    );
  }
}

class _ProfileContent extends StatelessWidget {
  const _ProfileContent({
    required this.profile,
    required this.controller,
    required this.compact,
    required this.selectedTab,
    required this.onTabSelected,
    required this.onEdit,
    required this.onSettings,
    required this.onFollowers,
    required this.onFollowing,
    required this.onMessage,
    required this.onViewShop,
    required this.onRefresh,
    required this.onLoadMore,
    required this.onComment,
    this.shopRepository,
    this.onOpenProduct,
    this.enableMockFixtures = false,
  });

  final UserProfile profile;
  final ProfileController controller;
  final bool compact;
  final ProfileTab selectedTab;
  final ValueChanged<ProfileTab> onTabSelected;
  final VoidCallback onEdit;
  final VoidCallback onSettings;
  final VoidCallback onFollowers;
  final VoidCallback onFollowing;
  final VoidCallback onMessage;
  final VoidCallback onViewShop;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onLoadMore;
  final ValueChanged<Post> onComment;
  final ShopRepository? shopRepository;
  final ValueChanged<Product>? onOpenProduct;
  final bool enableMockFixtures;

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.metrics.extentAfter < 300 &&
            controller.hasMorePostsFor(profile.id) &&
            !controller.isLoadingMorePostsFor(profile.id)) {
          onLoadMore();
        }
        return false;
      },
      child: RefreshIndicator(
        onRefresh: onRefresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                compact ? AppSpacing.sm : AppSpacing.lg,
                AppSpacing.md,
                compact ? AppSpacing.sm : AppSpacing.lg,
                0,
              ),
              sliver: SliverToBoxAdapter(child: _header(context)),
            ),
            ..._contentSlivers(),
            const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xxl)),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (controller.error != null) ...[
        MaterialBanner(
          content: Text(controller.error!),
          actions: [
            TextButton(
              key: const ValueKey('retry-profile-button'),
              onPressed: () => controller.loadProfile(profile.id),
              child: const Text('Thử lại'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
      ],
      Row(
        children: [
          Expanded(
            child: Text(
              profile.isCurrentUser ? 'Không gian của bạn' : 'Hồ sơ',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
            ),
          ),
          if (!profile.isCurrentUser)
            IconButton(
              tooltip: 'Chia sẻ hồ sơ',
              onPressed: () {},
              icon: const Icon(Icons.ios_share_rounded),
            ),
        ],
      ),
      const SizedBox(height: AppSpacing.md),
      ProfileHeader(
        profile: profile,
        compact: compact,
        onEdit: onEdit,
        onSettings: onSettings,
        onFollow: () => controller.toggleFollow(profile.id),
        onMessage: onMessage,
        onFollowers: onFollowers,
        onFollowing: onFollowing,
      ),
      const SizedBox(height: AppSpacing.lg),
      ProfileTabs(selected: selectedTab, onSelected: onTabSelected),
      const SizedBox(height: AppSpacing.lg),
    ],
  );

  List<Widget> _contentSlivers() {
    final horizontal = compact ? AppSpacing.sm : AppSpacing.lg;
    Widget padded(Widget child) => Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontal),
      child: child,
    );

    if (selectedTab != ProfileTab.posts) {
      final content = switch (selectedTab) {
        ProfileTab.media => ProfileMediaGrid(items: profile.media),
        ProfileTab.shop => ProfileShopGrid(
          profile: profile,
          repository: shopRepository,
          onViewShop: onViewShop,
          onProductPressed: onOpenProduct,
          enableMockFixtures: enableMockFixtures,
        ),
        ProfileTab.about => ProfileAboutPanel(profile: profile),
        ProfileTab.posts => const SizedBox.shrink(),
      };
      return [SliverToBoxAdapter(child: padded(content))];
    }

    if (controller.isLoading || controller.isPostsLoadingFor(profile.id)) {
      return const [
        SliverToBoxAdapter(
          key: ValueKey('profile-posts-loading'),
          child: Padding(
            padding: EdgeInsets.all(AppSpacing.xxl),
            child: Center(child: CircularProgressIndicator()),
          ),
        ),
      ];
    }
    if (controller.postsErrorFor(profile.id) != null) {
      return [
        SliverToBoxAdapter(
          key: const ValueKey('profile-posts-error'),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xxl),
            child: Center(
              child: FilledButton.tonal(
                key: const ValueKey('retry-profile-posts-button'),
                onPressed: () => controller.loadPosts(profile.id),
                child: const Text('Thử lại'),
              ),
            ),
          ),
        ),
      ];
    }
    final posts = controller.postsFor(profile.id);
    if (posts.isEmpty) {
      return const [
        SliverToBoxAdapter(
          child: _EmptyState(
            icon: Icons.post_add_rounded,
            text: 'Chưa có bài viết nào',
          ),
        ),
      ];
    }
    final loadingMore = controller.isLoadingMorePostsFor(profile.id);
    return [
      SliverPadding(
        padding: EdgeInsets.symmetric(horizontal: horizontal),
        sliver: SliverList.builder(
          key: const ValueKey('profile-post-list'),
          itemCount: posts.length + (loadingMore ? 1 : 0),
          itemBuilder: (context, index) {
            if (index == posts.length) {
              return const Padding(
                padding: EdgeInsets.all(AppSpacing.md),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final post = posts[index];
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: PostCard(
                post: post,
                onLike: () => controller.togglePostLike(profile.id, post.id),
                onSave: () => controller.togglePostSave(profile.id, post.id),
                onComment: () => onComment(post),
                onDelete: profile.isCurrentUser
                    ? () => controller.deletePost(profile.id, post.id)
                    : null,
              ),
            );
          },
        ),
      ),
    ];
  }
}

// Kept temporarily as the non-sliver reference layout for visual parity tests.
// ignore: unused_element
class _LegacyProfileContent extends StatelessWidget {
  const _LegacyProfileContent({
    required this.profile,
    required this.controller,
    required this.compact,
    required this.selectedTab,
    required this.onTabSelected,
    required this.onEdit,
    required this.onSettings,
    required this.onFollowers,
    required this.onFollowing,
    required this.onMessage,
    required this.onViewShop,
    required this.onRefresh,
    required this.onLoadMore,
    required this.onComment,
  });

  final UserProfile profile;
  final ProfileController controller;
  final bool compact;
  final ProfileTab selectedTab;
  final ValueChanged<ProfileTab> onTabSelected;
  final VoidCallback onEdit;
  final VoidCallback onSettings;
  final VoidCallback onFollowers;
  final VoidCallback onFollowing;
  final VoidCallback onMessage;
  final VoidCallback onViewShop;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onLoadMore;
  final ValueChanged<Post> onComment;

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.metrics.extentAfter < 300 &&
            controller.hasMorePostsFor(profile.id) &&
            !controller.isLoadingMorePostsFor(profile.id)) {
          onLoadMore();
        }
        return false;
      },
      child: RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            compact ? AppSpacing.sm : AppSpacing.lg,
            AppSpacing.md,
            compact ? AppSpacing.sm : AppSpacing.lg,
            AppSpacing.xxl,
          ),
          children: [
            if (controller.error != null) ...[
              MaterialBanner(
                content: Text(controller.error!),
                actions: [
                  TextButton(
                    key: const ValueKey('retry-profile-button'),
                    onPressed: () => controller.loadProfile(profile.id),
                    child: const Text('Thử lại'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            Row(
              children: [
                Expanded(
                  child: Text(
                    profile.isCurrentUser ? 'Không gian của bạn' : 'Hồ sơ',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                if (!profile.isCurrentUser)
                  IconButton(
                    tooltip: 'Chia sẻ hồ sơ',
                    onPressed: () {},
                    icon: const Icon(Icons.ios_share_rounded),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            ProfileHeader(
              profile: profile,
              compact: compact,
              onEdit: onEdit,
              onSettings: onSettings,
              onFollow: () => controller.toggleFollow(profile.id),
              onMessage: onMessage,
              onFollowers: onFollowers,
              onFollowing: onFollowing,
            ),
            const SizedBox(height: AppSpacing.lg),
            ProfileTabs(selected: selectedTab, onSelected: onTabSelected),
            const SizedBox(height: AppSpacing.lg),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              transitionBuilder: (child, animation) =>
                  FadeTransition(opacity: animation, child: child),
              child: KeyedSubtree(
                key: ValueKey(selectedTab),
                child: _TabContent(
                  profile: profile,
                  controller: controller,
                  onComment: onComment,
                  selected: selectedTab,
                  onViewShop: onViewShop,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TabContent extends StatelessWidget {
  const _TabContent({
    required this.profile,
    required this.controller,
    required this.onComment,
    required this.selected,
    required this.onViewShop,
  });

  final UserProfile profile;
  final ProfileController controller;
  final ValueChanged<Post> onComment;
  final ProfileTab selected;
  final VoidCallback onViewShop;

  @override
  Widget build(BuildContext context) {
    final posts = controller.postsFor(profile.id);
    return switch (selected) {
      ProfileTab.posts =>
        (controller.isLoading || controller.isPostsLoadingFor(profile.id))
            ? const Center(
                key: ValueKey('profile-posts-loading'),
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.xxl),
                  child: CircularProgressIndicator(),
                ),
              )
            : controller.postsErrorFor(profile.id) != null
            ? Center(
                key: const ValueKey('profile-posts-error'),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xxl),
                  child: Column(
                    children: [
                      const Text('Không thể tải bài viết'),
                      const SizedBox(height: AppSpacing.sm),
                      FilledButton.tonal(
                        key: const ValueKey('retry-profile-posts-button'),
                        onPressed: () => controller.loadPosts(profile.id),
                        child: const Text('Thử lại'),
                      ),
                    ],
                  ),
                ),
              )
            : posts.isEmpty
            ? const _EmptyState(
                icon: Icons.post_add_rounded,
                text: 'Chưa có bài viết nào',
              )
            : Column(
                key: const ValueKey('profile-post-list'),
                children: [
                  for (final post in posts) ...[
                    PostCard(
                      post: post,
                      onLike: () =>
                          controller.togglePostLike(profile.id, post.id),
                      onSave: () =>
                          controller.togglePostSave(profile.id, post.id),
                      onComment: () => onComment(post),
                      onDelete: profile.isCurrentUser
                          ? () => controller.deletePost(profile.id, post.id)
                          : null,
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  if (controller.isLoadingMorePostsFor(profile.id))
                    const Padding(
                      padding: EdgeInsets.all(AppSpacing.md),
                      child: CircularProgressIndicator(),
                    ),
                ],
              ),
      ProfileTab.media => ProfileMediaGrid(items: profile.media),
      ProfileTab.shop => ProfileShopGrid(
        profile: profile,
        onViewShop: onViewShop,
        enableMockFixtures: false,
      ),
      ProfileTab.about => ProfileAboutPanel(profile: profile),
    };
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(AppSpacing.xxl),
    child: Column(
      children: [
        Icon(icon, size: 42, color: Theme.of(context).colorScheme.outline),
        const SizedBox(height: AppSpacing.md),
        Text(text),
      ],
    ),
  );
}

class _ProfileRightSidebar extends StatelessWidget {
  const _ProfileRightSidebar({required this.profile, required this.controller});

  final UserProfile profile;
  final ProfileController controller;

  @override
  Widget build(BuildContext context) {
    final suggestions = controller.profiles
        .where((item) => item.id != profile.id && !item.isCurrentUser)
        .take(3)
        .toList();
    return ListView(
      key: const ValueKey('profile-right-sidebar'),
      padding: const EdgeInsets.only(top: AppSpacing.xl),
      children: [
        ProfileAboutPanel(profile: profile),
        const SizedBox(height: AppSpacing.md),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(AppRadius.extraLarge),
            border: Border.all(
              color: Theme.of(
                context,
              ).colorScheme.outlineVariant.withValues(alpha: .65),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Gợi ý kết nối',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: AppSpacing.md),
              for (final suggestion in suggestions)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: Row(
                    children: [
                      InkWell(
                        key: ValueKey('profile-suggestion-${suggestion.id}'),
                        mouseCursor: SystemMouseCursors.click,
                        onTap: () => ProfileNavigation.open(
                          context,
                          userId: suggestion.id,
                          controller: controller,
                        ),
                        borderRadius: BorderRadius.circular(24),
                        child: UserAvatar(
                          imageUrl: suggestion.avatarUrl,
                          size: 38,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: InkWell(
                          mouseCursor: SystemMouseCursors.click,
                          onTap: () => ProfileNavigation.open(
                            context,
                            userId: suggestion.id,
                            controller: controller,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                suggestion.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                suggestion.username,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: suggestion.isFollowing
                            ? 'Bỏ theo dõi'
                            : 'Theo dõi',
                        onPressed: () => controller.toggleFollow(suggestion.id),
                        icon: Icon(
                          suggestion.isFollowing
                              ? Icons.check_rounded
                              : Icons.add_rounded,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProfileLoadState extends StatelessWidget {
  const _ProfileLoadState({
    required this.loading,
    required this.message,
    required this.onRetry,
  });

  final bool loading;
  final String? message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: loading
        ? const CircularProgressIndicator()
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.person_off_outlined, size: 48),
              const SizedBox(height: AppSpacing.md),
              const Text('Không tìm thấy người dùng'),
              if (message != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(message!, style: Theme.of(context).textTheme.bodySmall),
              ],
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  if (Navigator.of(context).canPop())
                    OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back_rounded),
                      label: const Text('Quay lại'),
                    ),
                  FilledButton.tonal(
                    onPressed: onRetry,
                    child: const Text('Thử lại'),
                  ),
                ],
              ),
            ],
          ),
  );
}
