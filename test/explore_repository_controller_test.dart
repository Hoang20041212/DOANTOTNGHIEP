import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:social_commerce_app/core/api/api_client.dart';
import 'package:social_commerce_app/core/api/pagination_meta.dart';
import 'package:social_commerce_app/core/api/token_storage.dart';
import 'package:social_commerce_app/core/repositories/explore_repository.dart';
import 'package:social_commerce_app/core/repositories/repository_models.dart';
import 'package:social_commerce_app/core/repositories/user_repository.dart';
import 'package:social_commerce_app/data/explore_controller.dart';
import 'package:social_commerce_app/models/explore_item.dart';
import 'package:social_commerce_app/models/trending_topic.dart';
import 'package:social_commerce_app/models/discovery.dart';
import 'package:social_commerce_app/models/suggested_creator.dart';
import 'package:social_commerce_app/models/user.dart';
import 'package:social_commerce_app/repositories/api/explore_repository_impl.dart';

import 'helpers/fake_http_adapter.dart';

void main() {
  test(
    'explore repository parses aggregation and sends category/cursor',
    () async {
      final adapter = FakeHttpAdapter(
        (_) => FakeHttpResponse(200, {
          'success': true,
          'data': {
            'trending_topics': [
              {'title': 'Đà Lạt', 'slug': 'da-lat', 'post_count': 3},
            ],
            'suggested_creators': [
              {'id': 'u1', 'username': 'minh', 'display_name': 'Minh'},
            ],
            'content': [_itemJson('p1')],
          },
          'meta': {'next_cursor': 'next', 'has_more': true},
        }),
      );
      final dio = Dio()..httpClientAdapter = adapter;
      final client = ApiClient(
        tokenStorage: MemoryTokenStorage(accessToken: 'token'),
        dio: dio,
        refreshDio: Dio()..httpClientAdapter = adapter,
        baseUrl: 'https://example.test/api/v1',
      );
      final page = await ExploreRepositoryImpl(
        client,
      ).getExplore(category: 'video', cursor: 'cursor');
      expect(page.content.single.id, 'p1');
      expect(page.topics.single.name, 'Đà Lạt');
      expect(page.creators.single.userId, 'u1');
      expect(page.meta.nextCursor, 'next');
      expect(
        adapter.requests.single.queryParameters,
        containsPair('category', 'video'),
      );
      expect(
        adapter.requests.single.queryParameters,
        containsPair('cursor', 'cursor'),
      );
    },
  );

  test(
    'controller ignores stale search, deduplicates pagination and refreshes',
    () async {
      final repository = _ExploreRepository();
      final controller = ExploreController(repository, _UserRepository());
      final old = controller.search('d');
      final latest = controller.search('dalat');
      repository.searches['dalat']!.complete(_results([_item('new')]));
      await latest;
      repository.searches['d']!.complete(_results([_item('old')]));
      await old;
      expect(controller.content.single.id, 'new');

      controller.searchQuery = '';
      controller.hasMore = true;
      controller.nextCursor = 'next';
      repository.more.complete(
        ExplorePage(
          content: [_item('new'), _item('second')],
          topics: const [],
          creators: const [],
          meta: const PaginationMeta(hasMore: false),
        ),
      );
      await controller.loadMore();
      expect(controller.content.map((item) => item.id), ['new', 'second']);
    },
  );
}

Map<String, dynamic> _itemJson(String id) => {
  'id': id,
  'type': 'post',
  'title': 'Đà Lạt',
  'caption': 'caption',
  'creator': {'id': 'u1', 'username': 'minh', 'display_name': 'Minh'},
  'media': {'url': 'https://example.test/image.jpg', 'type': 'image'},
  'engagement': {'like_count': 2},
};

ExploreItem _item(String id) => ExploreItem.fromJson(_itemJson(id));
ExploreSearchResults _results(List<ExploreItem> items) => ExploreSearchResults(
  content: items,
  users: const [],
  meta: const PaginationMeta(hasMore: false),
);

class _ExploreRepository implements ExploreRepository {
  final searches = <String, Completer<ExploreSearchResults>>{};
  final more = Completer<ExplorePage>();

  @override
  Future<ExplorePage> getExplore({
    String category = 'for_you',
    String? cursor,
  }) {
    if (cursor != null) return more.future;
    return Future.value(
      const ExplorePage(
        content: [],
        topics: [],
        creators: [],
        meta: PaginationMeta(hasMore: false),
      ),
    );
  }

  @override
  Future<List<TrendingTopic>> getTrending() async => const [];

  @override
  Future<ExploreSearchResults> search(
    String query, {
    String type = 'all',
    String? cursor,
  }) {
    return (searches[query] ??= Completer<ExploreSearchResults>()).future;
  }

  @override
  Future<List<SearchHistoryEntry>> getSearchHistory() async => const [];
  @override
  Future<void> saveSearch(String query, {String type = 'all'}) async {}
  @override
  Future<void> deleteSearchHistory(String id) async {}
  @override
  Future<void> clearSearchHistory() async {}
  @override
  Future<List<SuggestedCreator>> mentionSuggestions(String query) async =>
      const [];
  @override
  Future<HashtagPage> getHashtag(
    String name, {
    String sort = 'top',
    String? cursor,
  }) => throw UnimplementedError();
  @override
  Future<void> dismissCreator(String userId) async {}
}

class _UserRepository implements UserRepository {
  @override
  Future<void> follow(String userId) async {}
  @override
  Future<void> unfollow(String userId) async {}
  @override
  Future<User> getUser(String id) => throw UnimplementedError();
  @override
  Future<PaginatedResult<User>> getFollowers(String userId, {String? cursor}) =>
      throw UnimplementedError();
  @override
  Future<PaginatedResult<User>> getFollowing(String userId, {String? cursor}) =>
      throw UnimplementedError();
  @override
  Future<User> updateCurrentUser(UserProfileUpdate update) =>
      throw UnimplementedError();
}
