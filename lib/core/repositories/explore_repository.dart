import '../../models/explore_item.dart';
import '../../models/suggested_creator.dart';
import '../../models/trending_topic.dart';
import '../../models/discovery.dart';
import '../api/pagination_meta.dart';

class ExplorePage {
  const ExplorePage({
    required this.content,
    required this.topics,
    required this.creators,
    required this.meta,
  });
  final List<ExploreItem> content;
  final List<TrendingTopic> topics;
  final List<SuggestedCreator> creators;
  final PaginationMeta meta;
}

class ExploreSearchResults {
  const ExploreSearchResults({
    required this.content,
    required this.users,
    required this.meta,
    this.hashtags = const [],
    this.shops = const [],
  });
  final List<ExploreItem> content;
  final List<SuggestedCreator> users;
  final PaginationMeta meta;
  final List<SearchHashtag> hashtags;
  final List<SearchShop> shops;
}

abstract interface class ExploreRepository {
  Future<ExplorePage> getExplore({String category = 'for_you', String? cursor});
  Future<List<TrendingTopic>> getTrending();
  Future<ExploreSearchResults> search(
    String query, {
    String type = 'all',
    String? cursor,
  });
  Future<List<SearchHistoryEntry>> getSearchHistory();
  Future<void> saveSearch(String query, {String type = 'all'});
  Future<void> deleteSearchHistory(String id);
  Future<void> clearSearchHistory();
  Future<List<SuggestedCreator>> mentionSuggestions(String query);
  Future<HashtagPage> getHashtag(
    String name, {
    String sort = 'top',
    String? cursor,
  });
  Future<void> dismissCreator(String userId);
}
