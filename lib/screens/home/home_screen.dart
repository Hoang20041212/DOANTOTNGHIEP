import 'package:flutter/material.dart';

import '../../data/feed_controller.dart';
import '../../data/profile_controller.dart';
import '../../data/moments_controller.dart';
import '../../core/repositories/media_repository.dart';
import '../../data/explore_controller.dart';
import '../../core/repositories/shop_repository.dart';
import '../../core/repositories/chat_repository.dart';
import '../../core/routing/profile_navigation.dart';
import '../../core/performance/performance_probe.dart';
import '../../models/post.dart';
import '../../models/product.dart';
import '../../models/moment.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_logo.dart';
import '../../widgets/home_right_sidebar.dart';
import '../../widgets/post_card.dart';
import '../../widgets/user_avatar.dart';
import 'comments_sheet.dart';
import 'create_post_screen.dart';
import 'create_moment_screen.dart';
import 'moment_viewer_screen.dart';
import 'share_post_sheet.dart';
import '../explore/hashtag_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.controller,
    this.profileController,
    this.currentUserId,
    this.mediaRepository,
    this.momentsController,
    this.onOpenProfile,
    this.onOpenNotifications,
    this.notificationCount = 0,
    this.exploreController,
    this.shopRepository,
    this.onOpenProduct,
    this.onOpenTrend,
    this.onOpenShop,
    this.chatRepository,
    this.onSearch,
  });

  final FeedController? controller;
  final ProfileController? profileController;
  final String? currentUserId;
  final MediaRepository? mediaRepository;
  final MomentsController? momentsController;
  final ValueChanged<String>? onOpenProfile;
  final VoidCallback? onOpenNotifications;
  final int notificationCount;
  final ExploreController? exploreController;
  final ShopRepository? shopRepository;
  final ValueChanged<Product>? onOpenProduct;
  final ValueChanged<String>? onOpenTrend;
  final VoidCallback? onOpenShop;
  final ChatRepository? chatRepository;
  final VoidCallback? onSearch;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _rightSidebarBreakpoint = 1400.0;
  static const _feedMaxWidth = 790.0;
  static const _rightSidebarWidth = 320.0;
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    widget.controller?.addListener(_refresh);
    widget.momentsController?.addListener(_refresh);
    widget.exploreController?.addListener(_refresh);
    _scrollController.addListener(_loadMore);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.controller?.loadInitial();
      widget.momentsController?.load();
      widget.exploreController?.load();
    });
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_refresh);
    widget.momentsController?.removeListener(_refresh);
    widget.exploreController?.removeListener(_refresh);
    _scrollController
      ..removeListener(_loadMore)
      ..dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _loadMore() {
    if (_scrollController.position.extentAfter < 500) {
      widget.controller?.loadMore();
    }
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openCreate() async {
    final controller = widget.controller;
    if (controller == null) {
      _message('Tạo bài viết cần kết nối API trong ứng dụng production.');
      return;
    }
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => CreatePostScreen(
          controller: controller,
          mediaRepository: widget.mediaRepository,
          mentionSuggestions: widget.exploreController?.mentionSuggestions,
        ),
      ),
    );
  }

  Future<void> _openCreateMoment() async {
    final controller = widget.momentsController;
    final media = widget.mediaRepository;
    if (controller == null || media == null) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            CreateMomentScreen(controller: controller, mediaRepository: media),
      ),
    );
  }

  void _openMoment(Moment moment) {
    final controller = widget.momentsController;
    if (controller == null || moment.isExpired) return;
    final moments = controller.moments;
    final index = moments.indexWhere((item) => item.id == moment.id);
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => MomentViewerScreen(
          moments: moments,
          initialIndex: index < 0 ? 0 : index,
          controller: controller,
          currentUserId: widget.currentUserId,
        ),
      ),
    );
  }

  void _openComments(Post post) {
    final controller = widget.controller;
    if (controller == null) {
      _message('Bình luận đang ở chế độ minh họa.');
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => CommentsSheet(
        post: post,
        getComments: controller.getComments,
        addComment: controller.addComment,
        errorMessage: () => controller.error,
        onOpenProfile: _openProfile,
        mentionSuggestions: widget.exploreController?.mentionSuggestions,
      ),
    );
  }

  void _openAuthor(Post post) {
    _openProfile(post.authorId);
  }

  void _openProfile(String userId) {
    if (userId.isEmpty) return;
    final profiles = widget.profileController;
    if (profiles != null) {
      ProfileNavigation.open(context, userId: userId, controller: profiles);
      return;
    }
    widget.onOpenProfile?.call(userId);
  }

  void _openHashtag(String name) {
    final explore = widget.exploreController;
    if (explore == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HashtagDetailScreen(
          name: name,
          controller: explore,
          onOpenProfile: _openProfile,
          onOpenHashtag: _openHashtag,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    PerformanceProbe.markBuild('HomeScreen');
    final width = MediaQuery.sizeOf(context).width;
    final showSidebar = width >= _rightSidebarBreakpoint;
    final feed = _feed();
    return Scaffold(
      key: const ValueKey('home-screen'),
      appBar: AppBar(
        titleSpacing: AppSpacing.md,
        title: width >= 900
            ? Text(
                'Trang chủ',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              )
            : const AppLogo(),
        actions: [
          IconButton.filledTonal(
            tooltip: 'Tìm kiếm',
            onPressed: widget.onSearch,
            icon: const Icon(Icons.search_rounded),
          ),
          const SizedBox(width: AppSpacing.xs),
          IconButton(
            tooltip: 'Thông báo',
            onPressed: widget.onOpenNotifications,
            icon: Badge(
              isLabelVisible: widget.notificationCount > 0,
              label: Text(
                widget.notificationCount > 9
                    ? '9+'
                    : '${widget.notificationCount}',
              ),
              child: const Icon(Icons.notifications_none_rounded),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          if (!showSidebar) {
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _feedMaxWidth),
                child: feed,
              ),
            );
          }
          final centered = (constraints.maxWidth - _feedMaxWidth) / 2;
          final latest =
              constraints.maxWidth -
              _feedMaxWidth -
              AppSpacing.xl -
              _rightSidebarWidth -
              AppSpacing.lg;
          final left = centered.clamp(AppSpacing.lg, latest).toDouble();
          return Row(
            children: [
              SizedBox(width: left),
              SizedBox(width: _feedMaxWidth, child: feed),
              const SizedBox(width: AppSpacing.xl),
              SizedBox(
                width: _rightSidebarWidth,
                child: HomeRightSidebar(
                  controller: widget.exploreController,
                  shopRepository: widget.shopRepository,
                  onOpenProfile: _openProfile,
                  onOpenProduct: widget.onOpenProduct,
                  onOpenTrend: widget.onOpenTrend,
                  onOpenShop: widget.onOpenShop,
                ),
              ),
              const Expanded(child: SizedBox.shrink()),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'create_post_fab',
        onPressed: _openCreate,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tạo bài viết'),
      ),
    );
  }

  Widget _feed() {
    final controller = widget.controller;
    final posts = controller?.posts ?? const <Post>[];
    return RefreshIndicator(
      onRefresh:
          controller?.refresh ??
          () => Future<void>.delayed(const Duration(milliseconds: 400)),
      child: CustomScrollView(
        key: const ValueKey('home-feed'),
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: _MomentsSection(
              controller: widget.momentsController,
              onCreate: _openCreateMoment,
              onOpen: _openMoment,
              onOpenProfile: _openProfile,
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: _Composer(
                onPressed: _openCreate,
                onProfile: widget.currentUserId == null
                    ? null
                    : () => _openProfile(widget.currentUserId!),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              child: Row(
                children: [
                  Container(
                    width: 4,
                    height: 22,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppTheme.brand, AppTheme.brandPink],
                      ),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    'Dành cho bạn',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (controller?.isLoading == true && posts.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (controller?.error != null && posts.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off_rounded, size: 44),
                    const SizedBox(height: AppSpacing.md),
                    const Text('Không thể tải bảng tin'),
                    FilledButton.tonal(
                      key: const ValueKey('retry-feed-button'),
                      onPressed: controller?.refresh,
                      child: const Text('Thử lại'),
                    ),
                  ],
                ),
              ),
            )
          else if (posts.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: Text('Chưa có bài viết nào')),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                AppSpacing.xxl,
              ),
              sliver: SliverList.separated(
                itemCount:
                    posts.length + (controller?.isLoadingMore == true ? 1 : 0),
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.md),
                itemBuilder: (context, index) {
                  if (index == posts.length) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final post = posts[index];
                  Widget card(Post value) => PostCard(
                    key: ValueKey('post-${value.id}'),
                    post: value,
                    onAuthor: () => _openAuthor(value),
                    onLike: controller == null
                        ? null
                        : () => controller.toggleLike(value.id),
                    onSave: controller == null
                        ? null
                        : () => controller.toggleSave(value.id),
                    onComment: () => _openComments(value),
                    onShare: () => SharePostSheet.show(
                      context,
                      post: value,
                      feedController: controller,
                      chatRepository: widget.chatRepository,
                    ),
                    onHashtag: _openHashtag,
                    onMention: _openProfile,
                    onDelete:
                        controller != null &&
                            value.authorId == widget.currentUserId
                        ? () => controller.deletePost(value.id)
                        : null,
                  );
                  if (controller == null) return card(post);
                  return ValueListenableBuilder<Post>(
                    valueListenable: controller.postListenable(post),
                    builder: (context, value, _) => card(value),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _MomentsSection extends StatelessWidget {
  const _MomentsSection({
    required this.controller,
    required this.onCreate,
    required this.onOpen,
    required this.onOpenProfile,
  });
  final MomentsController? controller;
  final VoidCallback onCreate;
  final ValueChanged<Moment> onOpen;
  final ValueChanged<String> onOpenProfile;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Text(
            'Moments',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          height: 96,
          child: controller == null
              ? const Center(child: Text('Moments cần kết nối API'))
              : controller!.isLoading && controller!.moments.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : controller!.error != null && controller!.moments.isEmpty
              ? Center(
                  child: TextButton.icon(
                    onPressed: controller!.load,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Thử tải lại Moments'),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  scrollDirection: Axis.horizontal,
                  itemCount: controller!.moments.length + 1,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: AppSpacing.sm),
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return InkWell(
                        key: const ValueKey('create-moment-button'),
                        onTap: onCreate,
                        borderRadius: BorderRadius.circular(40),
                        child: const SizedBox(
                          width: 72,
                          child: Column(
                            children: [
                              CircleAvatar(
                                radius: 30,
                                child: Icon(Icons.add_rounded),
                              ),
                              SizedBox(height: 4),
                              Text('Tạo mới', maxLines: 1),
                            ],
                          ),
                        ),
                      );
                    }
                    final moment = controller!.moments[index - 1];
                    final hours = moment.remaining.inHours.clamp(0, 24);
                    return InkWell(
                      onTap: () => onOpen(moment),
                      borderRadius: BorderRadius.circular(40),
                      child: SizedBox(
                        width: 72,
                        child: Column(
                          children: [
                            Container(
                              key: ValueKey('moment-user-${moment.userId}'),
                              padding: const EdgeInsets.all(2),
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  colors: [AppTheme.brand, AppTheme.brandPink],
                                ),
                              ),
                              child: UserAvatar(
                                imageUrl: moment.userAvatarUrl,
                                size: 56,
                              ),
                            ),
                            const SizedBox(height: 3),
                            InkWell(
                              mouseCursor: SystemMouseCursors.click,
                              onTap: () => onOpenProfile(moment.userId),
                              child: Text(
                                '${moment.userName} · ${hours}h',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    ),
  );
}

class _Composer extends StatelessWidget {
  const _Composer({required this.onPressed, required this.onProfile});
  final VoidCallback onPressed;
  final VoidCallback? onProfile;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.sm),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(AppRadius.extraLarge),
    ),
    child: Row(
      children: [
        InkWell(
          key: const ValueKey('home-current-user-avatar'),
          mouseCursor: SystemMouseCursors.click,
          onTap: onProfile,
          borderRadius: BorderRadius.circular(22),
          child: const UserAvatar(
            imageUrl: 'https://i.pravatar.cc/200?img=12',
            size: 40,
            showOnline: true,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: InkWell(
            onTap: onPressed,
            child: const Padding(
              padding: EdgeInsets.all(AppSpacing.md),
              child: Text('Chia sẻ khoảnh khắc...'),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Đăng ảnh (chưa hỗ trợ upload)',
          onPressed: onPressed,
          icon: const Icon(Icons.photo_outlined, color: AppTheme.success),
        ),
      ],
    ),
  );
}
