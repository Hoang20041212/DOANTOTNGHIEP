import 'package:flutter/foundation.dart';

import '../core/repositories/explore_repository.dart';
import '../core/repositories/post_repository.dart';
import '../core/repositories/shop_repository.dart';
import '../core/repositories/user_repository.dart';
import '../models/explore_item.dart';
import '../models/suggested_creator.dart';
import '../models/trending_topic.dart';
import '../models/discovery.dart';

class ExploreController extends ChangeNotifier {
  ExploreController(
    this._repository,
    this._userRepository, {
    PostRepository? postRepository,
    ShopRepository? shopRepository,
  }) : _postRepository = postRepository,
       _shopRepository = shopRepository;
  final ExploreRepository _repository;
  final UserRepository _userRepository;
  final PostRepository? _postRepository;
  final ShopRepository? _shopRepository;

  List<ExploreItem> content = [];
  List<TrendingTopic> topics = [];
  List<SuggestedCreator> creators = [];
  List<SearchHashtag> hashtags = [];
  List<SearchShop> shops = [];
  List<SearchHistoryEntry> recentSearches = [];
  String searchQuery = '';
  String searchType = 'all';
  String selectedCategory = 'for_you';
  bool isLoading = false;
  bool isSearching = false;
  bool isLoadingMore = false;
  String? error;
  String? nextCursor;
  bool hasMore = false;
  int _searchSequence = 0;

  Future<void> loadSearchHistory() async {
    try {
      recentSearches = await _repository.getSearchHistory();
      notifyListeners();
    } catch (_) {
      // Search remains usable when history cannot be loaded.
    }
  }

  Future<void> load({bool refresh = false}) async {
    if (isLoading) return;
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      final results = await Future.wait<Object>([
        _repository.getExplore(category: selectedCategory),
        _repository.getTrending(),
      ]);
      final page = results[0] as ExplorePage;
      content = _deduplicate(page.content);
      topics = results[1] as List<TrendingTopic>;
      creators = page.creators;
      nextCursor = page.meta.nextCursor;
      hasMore = page.meta.hasMore;
    } catch (_) {
      error = 'Không thể tải nội dung khám phá';
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> selectCategory(String category) async {
    if (selectedCategory == category && searchQuery.isEmpty) return;
    selectedCategory = category;
    searchQuery = '';
    nextCursor = null;
    hasMore = false;
    await load(refresh: true);
  }

  Future<void> search(String query, {String? type}) async {
    final normalized = query.trim();
    searchQuery = normalized;
    if (type != null) searchType = type;
    final sequence = ++_searchSequence;
    if (normalized.isEmpty) {
      await load(refresh: true);
      return;
    }
    isSearching = true;
    error = null;
    notifyListeners();
    try {
      final result = await _repository.search(normalized, type: searchType);
      if (sequence != _searchSequence) return;
      content = _deduplicate(result.content);
      creators = result.users;
      hashtags = result.hashtags;
      shops = result.shops;
      nextCursor = result.meta.nextCursor;
      hasMore = result.meta.hasMore;
    } catch (_) {
      if (sequence == _searchSequence) error = 'Không thể tìm kiếm';
    } finally {
      if (sequence == _searchSequence) {
        isSearching = false;
        notifyListeners();
      }
    }
  }

  Future<void> selectSearchType(String type) => search(searchQuery, type: type);

  Future<void> submitSearch() async {
    if (searchQuery.isEmpty) return;
    await _repository.saveSearch(searchQuery, type: searchType);
    await loadSearchHistory();
  }

  Future<void> useRecent(SearchHistoryEntry entry) async {
    searchType = entry.searchType;
    await search(entry.query);
    await submitSearch();
  }

  Future<void> deleteRecent(String id) async {
    final previous = recentSearches;
    recentSearches = recentSearches.where((item) => item.id != id).toList();
    notifyListeners();
    try {
      await _repository.deleteSearchHistory(id);
    } catch (_) {
      recentSearches = previous;
      notifyListeners();
    }
  }

  Future<void> clearRecent() async {
    final previous = recentSearches;
    recentSearches = [];
    notifyListeners();
    try {
      await _repository.clearSearchHistory();
    } catch (_) {
      recentSearches = previous;
      notifyListeners();
    }
  }

  Future<List<SuggestedCreator>> mentionSuggestions(String query) =>
      _repository.mentionSuggestions(query);

  Future<HashtagPage> getHashtag(
    String name, {
    String sort = 'top',
    String? cursor,
  }) => _repository.getHashtag(name, sort: sort, cursor: cursor);

  Future<void> loadMore() async {
    if (!hasMore || isLoadingMore || nextCursor == null) return;
    isLoadingMore = true;
    notifyListeners();
    try {
      if (searchQuery.isEmpty) {
        final page = await _repository.getExplore(
          category: selectedCategory,
          cursor: nextCursor,
        );
        content = _deduplicate([...content, ...page.content]);
        nextCursor = page.meta.nextCursor;
        hasMore = page.meta.hasMore;
      } else {
        final page = await _repository.search(
          searchQuery,
          type: searchType,
          cursor: nextCursor,
        );
        content = _deduplicate([...content, ...page.content]);
        creators = [...creators, ...page.users];
        hashtags = [...hashtags, ...page.hashtags];
        shops = [...shops, ...page.shops];
        nextCursor = page.meta.nextCursor;
        hasMore = page.meta.hasMore;
      }
    } finally {
      isLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> toggleFollow(SuggestedCreator creator) async {
    final existed = creators.any((item) => item.id == creator.id);
    creators = creators.where((item) => item.id != creator.id).toList();
    notifyListeners();
    try {
      await _userRepository.follow(creator.userId);
    } catch (_) {
      if (existed) creators = [creator, ...creators];
      error = 'Không thể theo dõi lúc này';
      notifyListeners();
    }
  }

  Future<void> dismissCreator(SuggestedCreator creator) async {
    final previous = creators;
    creators = creators.where((item) => item.id != creator.id).toList();
    notifyListeners();
    try {
      await _repository.dismissCreator(creator.userId);
    } catch (_) {
      creators = previous;
      notifyListeners();
    }
  }

  Future<void> toggleLike(ExploreItem item) => _optimisticItem(
    item,
    item.copyWith(isLiked: !item.isLiked),
    () => item.isLiked
        ? _postRepository!.unlikePost(item.id)
        : _postRepository!.likePost(item.id),
    enabled: _postRepository != null && item.type != ExploreItemType.shop,
  );

  Future<void> toggleSave(ExploreItem item) => _optimisticItem(
    item,
    item.copyWith(isSaved: !item.isSaved),
    () => item.isSaved
        ? _postRepository!.unsavePost(item.id)
        : _postRepository!.savePost(item.id),
    enabled: _postRepository != null && item.type != ExploreItemType.shop,
  );

  Future<void> toggleFavorite(ExploreItem item) => _optimisticItem(
    item,
    item.copyWith(isFavorite: !item.isFavorite),
    () => item.isFavorite
        ? _shopRepository!.unfavoriteProduct(item.id)
        : _shopRepository!.favoriteProduct(item.id),
    enabled: _shopRepository != null && item.type == ExploreItemType.shop,
  );

  Future<void> _optimisticItem(
    ExploreItem original,
    ExploreItem updated,
    Future<void> Function() request, {
    required bool enabled,
  }) async {
    if (!enabled) return;
    final index = content.indexWhere(
      (item) => item.id == original.id && item.type == original.type,
    );
    if (index < 0) return;
    content = [...content]..[index] = updated;
    notifyListeners();
    try {
      await request();
    } catch (_) {
      final rollback = content.indexWhere(
        (item) => item.id == original.id && item.type == original.type,
      );
      if (rollback >= 0) content = [...content]..[rollback] = original;
      error = 'Không thể cập nhật tương tác';
      notifyListeners();
    }
  }

  List<ExploreItem> _deduplicate(List<ExploreItem> items) {
    final seen = <String>{};
    return items
        .where((item) => seen.add('${item.type.name}:${item.id}'))
        .toList();
  }
}
