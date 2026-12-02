import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:social_commerce_app/core/repositories/repository_models.dart';
import 'package:social_commerce_app/core/routing/profile_navigation.dart';
import 'package:social_commerce_app/data/explore_mock_data.dart';
import 'package:social_commerce_app/data/profile_controller.dart';
import 'package:social_commerce_app/data/shop_mock_data.dart';
import 'package:social_commerce_app/models/chat_message.dart';
import 'package:social_commerce_app/models/chat_user.dart';
import 'package:social_commerce_app/models/post.dart';
import 'package:social_commerce_app/screens/explore/explore_screen.dart';
import 'package:social_commerce_app/screens/home/comments_sheet.dart';
import 'package:social_commerce_app/screens/profile/followers_screen.dart';
import 'package:social_commerce_app/theme/app_theme.dart';
import 'package:social_commerce_app/widgets/chat/chat_header.dart';
import 'package:social_commerce_app/widgets/chat/chat_info_panel.dart';
import 'package:social_commerce_app/widgets/chat/chat_message_bubble.dart';
import 'package:social_commerce_app/widgets/home_right_sidebar.dart';
import 'package:social_commerce_app/widgets/shop/product_card.dart';

void main() {
  testWidgets('comment author opens the comment User.id', (tester) async {
    String? openedId;
    await tester.pumpWidget(
      _app(
        CommentsSheet(
          post: _post,
          getComments: (_) async => [
            CommentSummary(
              id: 'comment-1',
              postId: _post.id,
              userId: 'profile_03',
              content: 'Một bình luận',
              likeCount: 0,
              createdAt: DateTime(2026),
              authorName: 'Hà My',
            ),
          ],
          addComment: (_, _) async => null,
          onOpenProfile: (id) => openedId = id,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('comment-author-profile_03')));
    expect(openedId, 'profile_03');
  });

  testWidgets('home sidebar has no demo creator fallback without API data', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const HomeRightSidebar()));
    expect(
      find.byKey(const ValueKey('home-suggestion-profile_03')),
      findsNothing,
    );
    expect(find.text('Chưa có gợi ý phù hợp'), findsOneWidget);
  });

  for (final type in ConnectionType.values) {
    testWidgets('${type.name} item pushes the selected profile', (
      tester,
    ) async {
      final controller = ProfileController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(
          FollowersScreen(
            controller: controller,
            profileId: controller.currentUserId,
            type: type,
          ),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('connection-profile_02')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('profile-screen-profile_02')),
        findsOneWidget,
      );
    });
  }

  testWidgets('Explore suggested creator exposes canonical userId', (
    tester,
  ) async {
    String? openedId;
    await tester.pumpWidget(
      _app(ExploreScreen(
        onOpenProfile: (id) => openedId = id,
        enableMockFixtures: true,
      )),
    );
    final target = find.byKey(
      ValueKey('creator-profile-${ExploreMockData.creators.first.userId}'),
    );
    await tester.ensureVisible(target);
    await tester.tap(target);
    expect(openedId, ExploreMockData.creators.first.userId);
  });

  testWidgets('chat header opens the other member, not current user', (
    tester,
  ) async {
    String? openedId;
    await tester.pumpWidget(
      _app(
        ChatHeader(
          user: _otherUser,
          showBackButton: false,
          onSearch: () {},
          onInfo: () {},
          onProfile: () => openedId = _otherUser.id,
        ),
      ),
    );
    await tester.tap(
      find.byKey(const ValueKey('chat-header-profile-other-user')),
    );
    expect(openedId, 'other-user');
    expect(openedId, isNot('current-user'));
  });

  testWidgets('chat info profile action opens the displayed user', (
    tester,
  ) async {
    String? openedId;
    await tester.pumpWidget(
      _app(
        ChatInfoPanel(
          user: _otherUser,
          onProfile: () => openedId = _otherUser.id,
        ),
      ),
    );
    await tester.tap(find.text('Trang cá nhân'));
    expect(openedId, 'other-user');
  });

  testWidgets('message sender avatar opens message.senderId', (tester) async {
    String? openedId;
    final message = ChatMessage(
      id: 'message-1',
      conversationId: 'conversation-1',
      senderId: 'sender-user',
      type: ChatMessageType.text,
      text: 'Xin chào',
      sentAt: _sentAt,
    );
    await tester.pumpWidget(
      _app(
        ChatMessageBubble(
          message: message,
          isMine: false,
          senderName: 'Người gửi',
          replyMessage: null,
          isLastMineMessage: false,
          searchQuery: '',
          onReply: () {},
          onReact: (_) {},
          onDelete: () {},
          onSenderProfile: () => openedId = message.senderId,
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('message-sender-sender-user')));
    expect(openedId, 'sender-user');
  });

  testWidgets('shop seller opens ownerUserId, never seller.id', (tester) async {
    String? openedId;
    final seller = ShopMockData.sellers.first;
    final product = ShopMockData.products.firstWhere(
      (item) => item.sellerId == seller.id,
    );
    await tester.pumpWidget(
      _app(
        SizedBox(
          width: 360,
          height: 620,
          child: ProductCard(
            product: product,
            seller: seller,
            onTap: () {},
            onAddToCart: () {},
            onSellerProfile: () => openedId = seller.ownerUserId,
          ),
        ),
      ),
    );
    await tester.tap(
      find.byKey(ValueKey('product-seller-${seller.ownerUserId}')),
    );
    expect(openedId, seller.ownerUserId);
    expect(openedId, isNot(seller.id));
  });

  testWidgets('current user id can open own ProfileScreen', (tester) async {
    final controller = ProfileController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => FilledButton(
            onPressed: () => ProfileNavigation.open(
              context,
              userId: controller.currentUserId,
              controller: controller,
            ),
            child: const Text('Mở hồ sơ'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Mở hồ sơ'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(ValueKey('profile-screen-${controller.currentUserId}')),
      findsOneWidget,
    );
  });
}

Widget _app(Widget child) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(body: child),
);

const _post = Post(
  id: 'post-1',
  userName: 'Tác giả',
  userHandle: '@author',
  avatarUrl: '',
  timeAgo: '1 phút',
  content: 'Nội dung',
  mediaUrl: '',
  mediaType: PostMediaType.image,
  likeCount: 0,
  commentCount: 1,
  shareCount: 0,
  authorId: 'author-user',
);

const _otherUser = ChatUser(
  id: 'other-user',
  displayName: 'Người đang chat',
  username: '@other',
);

final _sentAt = DateTime(2026, 1, 1);
