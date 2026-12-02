import '../../core/api/api_client.dart';
import '../../core/api/pagination_meta.dart';
import '../../core/repositories/explore_repository.dart';
import '../../models/explore_item.dart';
import '../../models/suggested_creator.dart';
import '../../models/trending_topic.dart';
import '../../models/discovery.dart';
import '../../models/post.dart';

class ExploreRepositoryImpl implements ExploreRepository {
  ExploreRepositoryImpl(this._client);
  final ApiClient _client;
  Map<String, dynamic> _map(Object? value) =>
      Map<String, dynamic>.from(value as Map);

  @override
  Future<ExplorePage> getExplore({
    String category = 'for_you',
    String? cursor,
  }) async {
    final response = await _client.get<Map<String, dynamic>>(
      '/explore',
      query: {'category': category, 'cursor': ?cursor},
      decoder: _map,
    );
    final data = response.data;
    return ExplorePage(
      content: (data['content'] as List? ?? const [])
          .map((e) => ExploreItem.fromJson(_map(e)))
          .toList(),
      topics: (data['trending_topics'] as List? ?? const [])
          .map((e) => TrendingTopic.fromJson(_map(e)))
          .toList(),
      creators: (data['suggested_creators'] as List? ?? const [])
          .map((e) => SuggestedCreator.fromJson(_map(e)))
          .toList(),
      meta: response.meta ?? const PaginationMeta(hasMore: false),
    );
  }

  @override
  Future<List<TrendingTopic>> getTrending() async =>
      (await _client.get<List<TrendingTopic>>(
        '/trending',
        decoder: (json) =>
            (json as List).map((e) => TrendingTopic.fromJson(_map(e))).toList(),
      )).data;

  @override
  Future<ExploreSearchResults> search(
    String query, {
    String type = 'all',
    String? cursor,
  }) async {
    final response = await _client.get<Object?>(
      '/search',
      query: {'q': query, 'type': type, 'cursor': ?cursor},
      decoder: (json) => json,
    );
    final users = <SuggestedCreator>[];
    final content = <ExploreItem>[];
    final hashtags = <SearchHashtag>[];
    final shops = <SearchShop>[];
    if (response.data is Map) {
      final data = _map(response.data);
      users.addAll(
        (data['users'] as List? ?? const []).map(
          (e) => SuggestedCreator.fromJson(_map(e)),
        ),
      );
      content.addAll(
        (data['posts'] as List? ?? const []).map(
          (e) => ExploreItem.fromPostJson(_map(e)),
        ),
      );
      hashtags.addAll(
        (data['hashtags'] as List? ?? const []).map(
          (e) => SearchHashtag.fromJson(_map(e)),
        ),
      );
      shops.addAll(
        (data['shops'] as List? ?? const []).map(
          (e) => SearchShop.fromJson(_map(e)),
        ),
      );
      content.addAll(
        (data['products'] as List? ?? const []).map(
          (e) => ExploreItem.fromProductJson(_map(e)),
        ),
      );
    } else if (response.data is List) {
      final list = response.data as List;
      if (type == 'users') {
        users.addAll(list.map((e) => SuggestedCreator.fromJson(_map(e))));
      }
      if (type == 'posts') {
        content.addAll(list.map((e) => ExploreItem.fromPostJson(_map(e))));
      }
      if (type == 'products') {
        content.addAll(list.map((e) => ExploreItem.fromProductJson(_map(e))));
      }
      if (type == 'hashtags') {
        hashtags.addAll(list.map((e) => SearchHashtag.fromJson(_map(e))));
      }
      if (type == 'shops') {
        shops.addAll(list.map((e) => SearchShop.fromJson(_map(e))));
      }
    }
    return ExploreSearchResults(
      content: content,
      users: users,
      meta: response.meta ?? const PaginationMeta(hasMore: false),
      hashtags: hashtags,
      shops: shops,
    );
  }

  @override
  Future<List<SearchHistoryEntry>> getSearchHistory() async =>
      (await _client.get<List<SearchHistoryEntry>>(
        '/search/history',
        decoder: (json) => (json as List)
            .map((e) => SearchHistoryEntry.fromJson(_map(e)))
            .toList(),
      )).data;

  @override
  Future<void> saveSearch(String query, {String type = 'all'}) async {
    await _client.post<Object?>(
      '/search/history',
      data: {'query': query, 'search_type': type},
      decoder: (json) => json,
    );
  }

  @override
  Future<void> deleteSearchHistory(String id) =>
      _client.delete('/search/history/$id');

  @override
  Future<void> clearSearchHistory() => _client.delete('/search/history');

  @override
  Future<List<SuggestedCreator>> mentionSuggestions(String query) async =>
      (await _client.get<List<SuggestedCreator>>(
        '/mentions/suggestions',
        query: {'q': query},
        decoder: (json) => (json as List)
            .map((e) => SuggestedCreator.fromJson(_map(e)))
            .toList(),
      )).data;

  @override
  Future<HashtagPage> getHashtag(
    String name, {
    String sort = 'top',
    String? cursor,
  }) async {
    final encoded = Uri.encodeComponent(name.replaceFirst('#', ''));
    final results = await Future.wait([
      _client.get<SearchHashtag>(
        '/hashtags/$encoded',
        decoder: (json) => SearchHashtag.fromJson(_map(json)),
      ),
      _client.get<List<Post>>(
        '/hashtags/$encoded/posts',
        query: {'sort': sort, 'cursor': ?cursor},
        decoder: (json) =>
            (json as List).map((e) => Post.fromJson(_map(e))).toList(),
      ),
    ]);
    final detail = results[0] as dynamic;
    final posts = results[1] as dynamic;
    return HashtagPage(
      hashtag: detail.data as SearchHashtag,
      posts: posts.data as List<Post>,
      hasMore: posts.meta?.hasMore == true,
      nextCursor: posts.meta?.nextCursor as String?,
    );
  }

  @override
  Future<void> dismissCreator(String userId) async {
    await _client.post<Object?>(
      '/suggested-creators/$userId/dismiss',
      data: const {},
      decoder: (json) => json,
    );
  }
}
