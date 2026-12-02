import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:social_commerce_app/core/api/pagination_meta.dart';
import 'package:social_commerce_app/core/repositories/explore_repository.dart';
import 'package:social_commerce_app/core/repositories/repository_models.dart';
import 'package:social_commerce_app/core/repositories/user_repository.dart';
import 'package:social_commerce_app/core/routing/app_routes.dart';
import 'package:social_commerce_app/core/routing/notification_deep_link.dart';
import 'package:social_commerce_app/data/explore_controller.dart';
import 'package:social_commerce_app/models/discovery.dart';
import 'package:social_commerce_app/models/post.dart';
import 'package:social_commerce_app/models/suggested_creator.dart';
import 'package:social_commerce_app/models/trending_topic.dart';
import 'package:social_commerce_app/models/user.dart';
import 'package:social_commerce_app/screens/explore/explore_screen.dart';
import 'package:social_commerce_app/screens/home/share_post_sheet.dart';
import 'package:social_commerce_app/widgets/clickable_post_text.dart';
import 'package:social_commerce_app/widgets/mention_autocomplete_field.dart';
import 'package:social_commerce_app/widgets/post_card.dart';

void main() {
  test(
    'canonical discovery routes and notification targets are centralized',
    () {
      expect(AppRoutes.post('p 1'), '/post/p%201');
      expect(AppRoutes.hashtag('#Lume 19'), '/hashtag/Lume%2019');
      expect(AppRoutes.product('product-1'), '/product/product-1');
      expect(AppRoutes.shopDetail('shop-1'), '/shop/shop-1');
      expect(AppRoutes.isDiscoveryTarget('/hashtag/lume19'), isTrue);
      expect(SharePostSheet.canonicalUrl('post-1'), contains('/post/post-1'));
      expect(
        NotificationDeepLinkRouter.resolve(
          type: 'x',
          deepLink: const {'route': 'hashtag', 'target_id': 'lume19'},
        ).destination,
        NotificationDestination.hashtag,
      );
    },
  );

  testWidgets('hashtags and resolved mentions are clickable without overflow', (
    tester,
  ) async {
    String? hashtag;
    String? userId;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 180,
            child: ClickablePostText(
              text: 'Hello #SàiGòn and @hoang with a long trailing sentence',
              mentionUserIds: const {'hoang': 'user-1'},
              onHashtag: (value) => hashtag = value,
              onMention: (value) => userId = value,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('post-token-#SàiGòn')));
    await tester.tap(find.byKey(const ValueKey('post-token-@hoang')));
    expect(hashtag, 'SàiGòn');
    expect(userId, 'user-1');
    expect(tester.takeException(), isNull);
  });

  testWidgets('mention autocomplete debounces and inserts canonical username', (
    tester,
  ) async {
    final text = TextEditingController();
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MentionAutocompleteField(
            controller: text,
            fieldKey: const ValueKey('mention-field'),
            suggestions: (query) async {
              calls++;
              return const [
                SuggestedCreator(
                  id: 'u1',
                  userId: 'u1',
                  name: 'Hoang',
                  handle: '@hoang',
                  bio: '',
                  avatarUrl: '',
                ),
              ];
            },
          ),
        ),
      ),
    );
    await tester.enterText(
      find.byKey(const ValueKey('mention-field')),
      'Hi @ho',
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(calls, 0);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(calls, 1);
    await tester.tap(find.byKey(const ValueKey('mention-u1')));
    expect(text.text, 'Hi @hoang ');
    await tester.pumpWidget(const SizedBox.shrink());
    text.dispose();
  });

  testWidgets(
    'unavailable repost renders safe fallback instead of original data',
    (tester) async {
      final post = _post('repost').copyWith();
      final repost = Post(
        id: post.id,
        userName: post.userName,
        userHandle: post.userHandle,
        avatarUrl: '',
        timeAgo: '',
        content: '',
        mediaUrl: '',
        mediaType: PostMediaType.image,
        likeCount: 0,
        commentCount: 0,
        shareCount: 0,
        postType: 'repost',
        originalAvailable: false,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: PostCard(post: repost)),
          ),
        ),
      );
      expect(
        find.byKey(const ValueKey('original-post-unavailable')),
        findsOneWidget,
      );
      expect(find.text('Nội dung gốc không còn khả dụng.'), findsOneWidget);
    },
  );

  testWidgets('Search V2 renders tabs and real recent-search actions', (
    tester,
  ) async {
    final repository = _ExploreRepository();
    final controller = ExploreController(repository, _UserRepository());
    await tester.pumpWidget(
      MaterialApp(home: ExploreScreen(controller: controller)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.byKey(const ValueKey('recent-searches')), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('explore-search-field')),
      'lume19',
    );
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();
    expect(find.byKey(const ValueKey('search-type-tabs')), findsOneWidget);
    expect(find.byKey(const ValueKey('search-hashtag-lume19')), findsOneWidget);
    expect(find.byKey(const ValueKey('search-shop-shop-1')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('search-tab-hashtags')));
    await tester.pump();
    expect(controller.searchType, 'hashtags');
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });
}

Post _post(String id) => Post(
  id: id,
  userName: 'User',
  userHandle: '@user',
  avatarUrl: '',
  timeAgo: '',
  content: 'Text',
  mediaUrl: '',
  mediaType: PostMediaType.image,
  likeCount: 0,
  commentCount: 0,
  shareCount: 0,
);

class _ExploreRepository implements ExploreRepository {
  @override
  Future<ExplorePage> getExplore({
    String category = 'for_you',
    String? cursor,
  }) async => const ExplorePage(
    content: [],
    topics: [],
    creators: [],
    meta: PaginationMeta(hasMore: false),
  );
  @override
  Future<List<TrendingTopic>> getTrending() async => const [];
  @override
  Future<ExploreSearchResults> search(
    String query, {
    String type = 'all',
    String? cursor,
  }) async => ExploreSearchResults(
    content: const [],
    users: const [],
    hashtags: const [
      SearchHashtag(
        id: 'tag-1',
        name: 'Lume19',
        normalizedName: 'lume19',
        postCount: 2,
      ),
    ],
    shops: const [
      SearchShop(
        id: 'shop-1',
        name: 'Shop 1',
        slug: 'shop-1',
        logoUrl: '',
        ownerName: 'Owner',
        rating: 4.5,
        productCount: 3,
        isVerified: true,
      ),
    ],
    meta: const PaginationMeta(hasMore: false),
  );
  @override
  Future<List<SearchHistoryEntry>> getSearchHistory() async => const [
    SearchHistoryEntry(id: 'history-1', query: 'flutter', searchType: 'all'),
  ];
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
