import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/explore_mock_data.dart';
import '../../data/explore_controller.dart';
import '../../models/explore_item.dart';
import '../../models/suggested_creator.dart';
import '../../models/trending_topic.dart';
import '../../models/discovery.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/explore/explore_content_card.dart';
import '../../widgets/explore/explore_right_sidebar.dart';
import '../../widgets/explore/explore_search_bar.dart';
import '../../widgets/explore/explore_topic_chips.dart';
import '../../widgets/explore/suggested_creator_card.dart';
import '../../widgets/explore/trending_section.dart';
import '../../widgets/network_media.dart';
import '../../widgets/user_avatar.dart';
import 'hashtag_detail_screen.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({
    super.key,
    this.controller,
    this.onOpenProfile,
    this.onOpenProduct,
    this.onOpenShop,
    this.enableMockFixtures = false,
  });

  final ExploreController? controller;
  final ValueChanged<String>? onOpenProfile;
  final ValueChanged<String>? onOpenProduct;
  final ValueChanged<String>? onOpenShop;
  final bool enableMockFixtures;

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  static const double _rightSidebarBreakpoint = 1400;
  static const double _contentMaxWidth = 1150;
  static const double _desktopLayoutMaxWidth = 1480;
  static const double _rightSidebarWidth = 310;

  final TextEditingController _searchController = TextEditingController();
  final Set<String> _followedCreatorIds = {};
  Timer? _searchDebounce;

  String _selectedCategory = 'Dành cho bạn';
  String _query = '';

  static final _categories = Map<String, String>.fromIterables(
    const [
      'Dành cho bạn',
      'Đang hot',
      'Công nghệ',
      'Du lịch',
      'Nhiếp ảnh',
      'Giải trí',
      'Phong cách sống',
      'Video',
      'Shop',
    ],
    const [
      'for_you',
      'trending',
      'technology',
      'travel',
      'photography',
      'entertainment',
      'lifestyle',
      'video',
      'shop',
    ],
  );

  @override
  void initState() {
    super.initState();
    widget.controller?.addListener(_controllerChanged);
    widget.controller?.loadSearchHistory();
  }

  void _controllerChanged() {
    if (mounted) setState(() {});
  }

  List<ExploreItem> get _filteredItems {
    if (widget.controller case final controller?) return controller.content;
    if (!widget.enableMockFixtures) return const <ExploreItem>[];
    return ExploreMockData.items.where((item) {
      final matchesCategory = switch (_selectedCategory) {
        'Dành cho bạn' => true,
        'Đang hot' => item.isTrending,
        'Video' => item.type == ExploreItemType.video,
        'Shop' => item.type == ExploreItemType.shop,
        _ => item.category == _selectedCategory,
      };
      return matchesCategory && item.matches(_query);
    }).toList();
  }

  int _columnCount(double width) {
    if (width >= 1600) return 4;
    if (width >= 1000) return 3;
    return 2;
  }

  void _toggleFollow(SuggestedCreator creator) {
    if (widget.controller case final controller?) {
      controller.toggleFollow(creator);
      return;
    }
    setState(() {
      if (!_followedCreatorIds.add(creator.id)) {
        _followedCreatorIds.remove(creator.id);
      }
    });
  }

  void _selectTopic(TrendingTopic topic) {
    _searchDebounce?.cancel();
    setState(() {
      _selectedCategory = topic.category;
      _query = '';
      _searchController.clear();
    });
    widget.controller?.search(topic.name);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      setState(() => _query = value);
      widget.controller?.search(value);
    });
  }

  void _submitSearch(String value) {
    _searchDebounce?.cancel();
    setState(() => _query = value.trim());
    widget.controller
        ?.search(value)
        .then((_) => widget.controller?.submitSearch());
  }

  void _openHashtag(String name) {
    final controller = widget.controller;
    if (controller == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HashtagDetailScreen(
          name: name,
          controller: controller,
          onOpenProfile: widget.onOpenProfile,
          onOpenHashtag: _openHashtag,
        ),
      ),
    );
  }

  void _selectCategory(String label) {
    setState(() => _selectedCategory = label);
    widget.controller?.selectCategory(_categories[label] ?? 'for_you');
  }

  Future<void> _openItem(ExploreItem item) async {
    if (item.type == ExploreItemType.shop && widget.onOpenProduct != null) {
      widget.onOpenProduct!(item.id);
      return;
    }
    final isMobile = MediaQuery.sizeOf(context).width < 700;
    if (isMobile) {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        builder: (context) => FractionallySizedBox(
          heightFactor: .9,
          child: _ExploreItemDetail(
            item: item,
            showCloseButton: false,
            onOpenProfile: widget.onOpenProfile,
            onLike: widget.controller == null
                ? null
                : () => widget.controller!.toggleLike(item),
            onSave: widget.controller == null
                ? null
                : () => widget.controller!.toggleSave(item),
            onFavorite: widget.controller == null
                ? null
                : () => widget.controller!.toggleFavorite(item),
          ),
        ),
      );
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        clipBehavior: Clip.antiAlias,
        insetPadding: const EdgeInsets.all(AppSpacing.xl),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 760,
            maxHeight: MediaQuery.sizeOf(context).height * .86,
          ),
          child: _ExploreItemDetail(
            item: item,
            showCloseButton: true,
            onOpenProfile: widget.onOpenProfile,
            onLike: widget.controller == null
                ? null
                : () => widget.controller!.toggleLike(item),
            onSave: widget.controller == null
                ? null
                : () => widget.controller!.toggleSave(item),
            onFavorite: widget.controller == null
                ? null
                : () => widget.controller!.toggleFavorite(item),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_controllerChanged);
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final windowWidth = MediaQuery.sizeOf(context).width;
    final showRightSidebar = windowWidth >= _rightSidebarBreakpoint;
    final items = _filteredItems;
    final topics = widget.controller?.topics ??
        (widget.enableMockFixtures
            ? ExploreMockData.topics
            : const <TrendingTopic>[]);
    final creators = widget.controller?.creators ??
        (widget.enableMockFixtures
            ? ExploreMockData.creators
            : const <SuggestedCreator>[]);
    final content = _ExploreContent(
      items: items,
      columnCount: _columnCount(windowWidth),
      compact: windowWidth < 700,
      showCreators: !showRightSidebar,
      selectedCategory: _selectedCategory,
      searchController: _searchController,
      query: _query,
      followedCreatorIds: _followedCreatorIds,
      onSearchChanged: _onSearchChanged,
      onCategorySelected: _selectCategory,
      onTopicPressed: _selectTopic,
      onFollow: _toggleFollow,
      onItemPressed: _openItem,
      onOpenProfile: widget.onOpenProfile,
      topics: topics,
      creators: creators,
      onRefresh: () =>
          widget.controller?.load(refresh: true) ?? Future<void>.value(),
      onLoadMore: widget.controller?.loadMore,
      isLoading: widget.controller?.isLoading == true,
      error: widget.controller?.error,
      controller: widget.controller,
      onSearchSubmitted: _submitSearch,
      onOpenHashtag: _openHashtag,
      onOpenShop: widget.onOpenShop,
    );

    return Scaffold(
      key: const ValueKey('explore-screen'),
      appBar: AppBar(
        titleSpacing: AppSpacing.md,
        title: Text(
          'Khám phá',
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Nội dung đã lưu',
            onPressed: () {},
            icon: const Icon(Icons.bookmarks_outlined),
          ),
          const SizedBox(width: AppSpacing.md),
        ],
      ),
      body: showRightSidebar
          ? Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: _desktopLayoutMaxWidth,
                ),
                child: Row(
                  children: [
                    Expanded(child: content),
                    const SizedBox(width: AppSpacing.xl),
                    SizedBox(
                      width: _rightSidebarWidth,
                      child: ExploreRightSidebar(
                        topics: topics,
                        creators: creators,
                        shopItems: items
                            .where((item) => item.type == ExploreItemType.shop)
                            .toList(),
                        followedCreatorIds: _followedCreatorIds,
                        onFollow: _toggleFollow,
                        onTopicPressed: _selectTopic,
                        onItemPressed: _openItem,
                        onCreatorPressed: (creator) =>
                            widget.onOpenProfile?.call(creator.userId),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _contentMaxWidth),
                child: content,
              ),
            ),
    );
  }
}

class _ExploreContent extends StatelessWidget {
  const _ExploreContent({
    required this.items,
    required this.columnCount,
    required this.compact,
    required this.showCreators,
    required this.selectedCategory,
    required this.searchController,
    required this.query,
    required this.followedCreatorIds,
    required this.onSearchChanged,
    required this.onCategorySelected,
    required this.onTopicPressed,
    required this.onFollow,
    required this.onItemPressed,
    required this.onOpenProfile,
    required this.topics,
    required this.creators,
    required this.onRefresh,
    required this.onLoadMore,
    required this.isLoading,
    required this.error,
    required this.controller,
    required this.onSearchSubmitted,
    required this.onOpenHashtag,
    required this.onOpenShop,
  });

  final List<ExploreItem> items;
  final int columnCount;
  final bool compact;
  final bool showCreators;
  final String selectedCategory;
  final TextEditingController searchController;
  final String query;
  final Set<String> followedCreatorIds;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String> onCategorySelected;
  final ValueChanged<TrendingTopic> onTopicPressed;
  final ValueChanged<SuggestedCreator> onFollow;
  final ValueChanged<ExploreItem> onItemPressed;
  final ValueChanged<String>? onOpenProfile;
  final List<TrendingTopic> topics;
  final List<SuggestedCreator> creators;
  final Future<void> Function() onRefresh;
  final VoidCallback? onLoadMore;
  final bool isLoading;
  final String? error;
  final ExploreController? controller;
  final ValueChanged<String> onSearchSubmitted;
  final ValueChanged<String> onOpenHashtag;
  final ValueChanged<String>? onOpenShop;

  @override
  Widget build(BuildContext context) {
    final horizontalPadding = compact ? AppSpacing.md : AppSpacing.lg;
    final colorScheme = Theme.of(context).colorScheme;
    final hasSearchResults =
        items.isNotEmpty ||
        (controller?.creators.isNotEmpty ?? false) ||
        (controller?.hashtags.isNotEmpty ?? false) ||
        (controller?.shops.isNotEmpty ?? false);

    if (isLoading && items.isEmpty) {
      return const Center(
        key: ValueKey('explore-loading'),
        child: CircularProgressIndicator(),
      );
    }
    if (error != null && items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(error!, key: const ValueKey('explore-error')),
            const SizedBox(height: AppSpacing.md),
            FilledButton(
              onPressed: onRefresh,
              child: const Text('Thá»­ láº¡i'),
            ),
          ],
        ),
      );
    }
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.metrics.extentAfter < 500) onLoadMore?.call();
        return false;
      },
      child: RefreshIndicator(
        onRefresh: onRefresh,
        child: CustomScrollView(
          key: const PageStorageKey('explore-scroll-view'),
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  AppSpacing.lg,
                  horizontalPadding,
                  AppSpacing.md,
                ),
                child: ExploreSearchBar(
                  controller: searchController,
                  onChanged: onSearchChanged,
                  onSubmitted: onSearchSubmitted,
                ),
              ),
            ),
            if (query.isEmpty &&
                controller != null &&
                controller!.recentSearches.isNotEmpty)
              SliverToBoxAdapter(
                child: _RecentSearches(
                  controller: controller!,
                  onSelected: (entry) {
                    searchController.text = entry.query;
                    onSearchSubmitted(entry.query);
                  },
                ),
              ),
            if (query.isNotEmpty && controller != null)
              SliverToBoxAdapter(
                child: _SearchTypeTabs(controller: controller!),
              ),
            if (query.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                  child: ExploreTopicChips(
                    topics: _ExploreScreenState._categories.keys.toList(),
                    selectedTopic: selectedCategory,
                    onSelected: onCategorySelected,
                  ),
                ),
              ),
            if (query.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    AppSpacing.xl,
                    horizontalPadding,
                    0,
                  ),
                  child: TrendingSection(
                    topics: topics,
                    onTopicPressed: onTopicPressed,
                  ),
                ),
              ),
            if (query.isEmpty && showCreators)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    AppSpacing.xl,
                    0,
                    0,
                  ),
                  child: _SuggestedCreatorsSection(
                    rightPadding: horizontalPadding,
                    followedCreatorIds: followedCreatorIds,
                    onFollow: onFollow,
                    onOpenProfile: onOpenProfile,
                    creators: creators,
                  ),
                ),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  AppSpacing.xl,
                  horizontalPadding,
                  AppSpacing.md,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        query.isEmpty
                            ? 'Khám phá nội dung'
                            : 'Kết quả tìm kiếm',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -.3,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        '${items.length} nội dung',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (query.isNotEmpty &&
                controller != null &&
                controller!.creators.isNotEmpty)
              SliverToBoxAdapter(
                child: _SearchUsers(
                  items: controller!.creators,
                  onOpenProfile: onOpenProfile,
                ),
              ),
            if (query.isNotEmpty &&
                controller != null &&
                controller!.hashtags.isNotEmpty)
              SliverToBoxAdapter(
                child: _SearchHashtags(
                  items: controller!.hashtags,
                  onOpen: onOpenHashtag,
                ),
              ),
            if (query.isNotEmpty &&
                controller != null &&
                controller!.shops.isNotEmpty)
              SliverToBoxAdapter(
                child: _SearchShops(
                  items: controller!.shops,
                  onOpen: onOpenShop,
                ),
              ),
            if (items.isEmpty && (query.isEmpty || !hasSearchResults))
              SliverFillRemaining(
                hasScrollBody: false,
                child: _EmptyExploreResult(query: query),
              ),
            if (items.isNotEmpty)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  0,
                  horizontalPadding,
                  AppSpacing.xxl,
                ),
                sliver: SliverGrid(
                  key: const ValueKey('explore-grid'),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columnCount,
                    mainAxisSpacing: AppSpacing.md,
                    crossAxisSpacing: AppSpacing.md,
                    childAspectRatio: columnCount == 2 ? .72 : .78,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => ExploreContentCard(
                      key: ValueKey(items[index].id),
                      item: items[index],
                      onTap: () => onItemPressed(items[index]),
                      onCreatorTap: () =>
                          onOpenProfile?.call(items[index].creatorId),
                    ),
                    childCount: items.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SearchTypeTabs extends StatelessWidget {
  const _SearchTypeTabs({required this.controller});
  final ExploreController controller;
  static const _types = <String, String>{
    'all': 'Tất cả',
    'users': 'Người dùng',
    'posts': 'Bài viết',
    'hashtags': 'Hashtag',
    'products': 'Sản phẩm',
    'shops': 'Shop',
  };

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    key: const ValueKey('search-type-tabs'),
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.lg,
      vertical: AppSpacing.sm,
    ),
    child: Row(
      children: _types.entries
          .map(
            (entry) => Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: ChoiceChip(
                key: ValueKey('search-tab-${entry.key}'),
                label: Text(entry.value),
                selected: controller.searchType == entry.key,
                onSelected: (_) => controller.selectSearchType(entry.key),
              ),
            ),
          )
          .toList(),
    ),
  );
}

class _RecentSearches extends StatelessWidget {
  const _RecentSearches({required this.controller, required this.onSelected});
  final ExploreController controller;
  final ValueChanged<SearchHistoryEntry> onSelected;

  @override
  Widget build(BuildContext context) => Padding(
    key: const ValueKey('recent-searches'),
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Tìm kiếm gần đây',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            TextButton(
              key: const ValueKey('clear-search-history'),
              onPressed: controller.clearRecent,
              child: const Text('Xóa tất cả'),
            ),
          ],
        ),
        ...controller.recentSearches.map(
          (entry) => ListTile(
            key: ValueKey('recent-${entry.id}'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.history_rounded),
            title: Text(entry.query),
            subtitle: Text(entry.searchType),
            onTap: () => onSelected(entry),
            trailing: IconButton(
              onPressed: () => controller.deleteRecent(entry.id),
              icon: const Icon(Icons.close_rounded),
            ),
          ),
        ),
      ],
    ),
  );
}

class _SearchUsers extends StatelessWidget {
  const _SearchUsers({required this.items, required this.onOpenProfile});
  final List<SuggestedCreator> items;
  final ValueChanged<String>? onOpenProfile;
  @override
  Widget build(BuildContext context) => _SearchSection(
    title: 'Người dùng',
    children: items
        .map(
          (item) => ListTile(
            key: ValueKey('search-user-${item.userId}'),
            leading: UserAvatar(imageUrl: item.avatarUrl, size: 40),
            title: Text(item.name),
            subtitle: Text(item.handle),
            trailing: item.isVerified
                ? const Icon(Icons.verified_rounded)
                : null,
            onTap: () => onOpenProfile?.call(item.userId),
          ),
        )
        .toList(),
  );
}

class _SearchHashtags extends StatelessWidget {
  const _SearchHashtags({required this.items, required this.onOpen});
  final List<SearchHashtag> items;
  final ValueChanged<String> onOpen;
  @override
  Widget build(BuildContext context) => _SearchSection(
    title: 'Hashtag',
    children: items
        .map(
          (item) => ListTile(
            key: ValueKey('search-hashtag-${item.normalizedName}'),
            leading: const CircleAvatar(child: Text('#')),
            title: Text('#${item.name}'),
            subtitle: Text('${item.postCount} bài viết'),
            onTap: () => onOpen(item.normalizedName),
          ),
        )
        .toList(),
  );
}

class _SearchShops extends StatelessWidget {
  const _SearchShops({required this.items, required this.onOpen});
  final List<SearchShop> items;
  final ValueChanged<String>? onOpen;
  @override
  Widget build(BuildContext context) => _SearchSection(
    title: 'Shop',
    children: items
        .map(
          (item) => ListTile(
            key: ValueKey('search-shop-${item.id}'),
            leading: UserAvatar(imageUrl: item.logoUrl, size: 40),
            title: Row(
              children: [
                Flexible(child: Text(item.name)),
                if (item.isVerified)
                  const Padding(
                    padding: EdgeInsets.only(left: 4),
                    child: Icon(Icons.verified_rounded, size: 16),
                  ),
              ],
            ),
            subtitle: Text(
              '${item.productCount} sản phẩm · ${item.rating.toStringAsFixed(1)}★',
            ),
            onTap: () => onOpen?.call(item.id),
          ),
        )
        .toList(),
  );
}

class _SearchSection extends StatelessWidget {
  const _SearchSection({required this.title, required this.children});
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.lg,
      vertical: AppSpacing.sm,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        ...children,
      ],
    ),
  );
}

class _SuggestedCreatorsSection extends StatelessWidget {
  const _SuggestedCreatorsSection({
    required this.rightPadding,
    required this.followedCreatorIds,
    required this.onFollow,
    required this.onOpenProfile,
    required this.creators,
  });

  final double rightPadding;
  final Set<String> followedCreatorIds;
  final ValueChanged<SuggestedCreator> onFollow;
  final ValueChanged<String>? onOpenProfile;
  final List<SuggestedCreator> creators;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Creator bạn có thể thích',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          height: 180,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: creators.length,
            padding: EdgeInsets.only(right: rightPadding),
            separatorBuilder: (context, index) =>
                const SizedBox(width: AppSpacing.md),
            itemBuilder: (context, index) {
              final creator = creators[index];
              return SuggestedCreatorCard(
                creator: creator,
                isFollowing: followedCreatorIds.contains(creator.id),
                onFollow: () => onFollow(creator),
                onProfile: () => onOpenProfile?.call(creator.userId),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _EmptyExploreResult extends StatelessWidget {
  const _EmptyExploreResult({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.travel_explore_rounded,
              size: 48,
              color: colorScheme.outline,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Chưa tìm thấy nội dung phù hợp',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              query.isEmpty
                  ? 'Hãy thử một chủ đề khác.'
                  : 'Thử tìm kiếm bằng từ khóa ngắn hơn.',
              style: TextStyle(color: colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExploreItemDetail extends StatelessWidget {
  const _ExploreItemDetail({
    required this.item,
    required this.showCloseButton,
    required this.onOpenProfile,
    this.onLike,
    this.onSave,
    this.onFavorite,
  });

  final ExploreItem item;
  final bool showCloseButton;
  final ValueChanged<String>? onOpenProfile;
  final VoidCallback? onLike;
  final VoidCallback? onSave;
  final VoidCallback? onFavorite;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: colorScheme.surface,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(AppRadius.extraLarge),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!showCloseButton)
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  margin: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
              ),
            Stack(
              children: [
                AspectRatio(
                  aspectRatio: 16 / 10,
                  child: NetworkMedia(url: item.mediaUrl),
                ),
                if (showCloseButton)
                  Positioned(
                    top: AppSpacing.sm,
                    right: AppSpacing.sm,
                    child: IconButton.filledTonal(
                      tooltip: 'Đóng',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    key: ValueKey('explore-detail-creator-${item.creatorId}'),
                    mouseCursor: SystemMouseCursors.click,
                    onTap: () => onOpenProfile?.call(item.creatorId),
                    borderRadius: BorderRadius.circular(AppRadius.medium),
                    child: Row(
                      children: [
                        UserAvatar(imageUrl: item.creatorAvatarUrl, size: 44),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.creatorName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                item.creatorHandle,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        if (item.price case final price?)
                          Text(
                            price,
                            style: TextStyle(
                              color: colorScheme.primary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    item.title,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(item.caption, style: const TextStyle(height: 1.5)),
                  const SizedBox(height: AppSpacing.lg),
                  Wrap(
                    spacing: AppSpacing.sm,
                    children: [
                      _DetailAction(
                        icon: item.type == ExploreItemType.shop
                            ? (item.isFavorite
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded)
                            : (item.isLiked
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded),
                        label: 'Thích',
                        onPressed: item.type == ExploreItemType.shop
                            ? (onFavorite ?? () {})
                            : (onLike ?? () {}),
                      ),
                      _DetailAction(
                        icon: item.isSaved
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        label: 'Bình luận',
                        onPressed: onSave ?? () {},
                      ),
                      _DetailAction(
                        icon: Icons.ios_share_rounded,
                        label: 'Chia sẻ',
                        onPressed: () {},
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailAction extends StatelessWidget {
  const _DetailAction({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 20),
      label: Text(label),
    );
  }
}
