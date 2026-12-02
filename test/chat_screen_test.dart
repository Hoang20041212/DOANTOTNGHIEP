import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:social_commerce_app/data/chat_controller.dart';
import 'package:social_commerce_app/models/chat_message.dart';
import 'package:social_commerce_app/screens/chat/conversations_screen.dart';
import 'package:social_commerce_app/theme/app_theme.dart';
import 'package:social_commerce_app/widgets/chat/chat_message_bubble.dart';
import 'package:social_commerce_app/widgets/user_avatar.dart';

void main() {
  ChatMessage groupedMessage(
    String id,
    String senderId,
    String text,
    int minute,
  ) => ChatMessage(
    id: id,
    conversationId: 'group',
    senderId: senderId,
    type: ChatMessageType.text,
    text: text,
    sentAt: DateTime(2026, 1, 1, 19, minute),
  );

  Widget groupedBubble(
    ChatMessage message, {
    required bool first,
    required bool last,
  }) => ChatMessageBubble(
    message: message,
    isMine: false,
    senderName: message.senderId == 'manh' ? 'Trần Trọng Mạnh' : 'Nguyễn Văn A',
    replyMessage: null,
    isLastMineMessage: false,
    isFirstInGroup: first,
    isLastInGroup: last,
    showSenderName: true,
    searchQuery: '',
    onReply: () {},
    onReact: (_) {},
    onDelete: () {},
  );

  Future<void> pumpReplyBubble(
    WidgetTester tester, {
    required Size size,
    required bool isMine,
    required String messageText,
    required String replyText,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final reply = ChatMessage(
      id: 'original',
      conversationId: 'conversation',
      senderId: isMine ? 'other' : 'current',
      type: ChatMessageType.text,
      text: replyText,
      sentAt: DateTime(2026),
    );
    final message = ChatMessage(
      id: 'reply',
      conversationId: 'conversation',
      senderId: isMine ? 'current' : 'other',
      type: ChatMessageType.text,
      text: messageText,
      sentAt: DateTime(2026, 1, 1, 12),
      replyToMessageId: reply.id,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ChatMessageBubble(
            message: message,
            isMine: isMine,
            senderName: isMine ? 'Bạn' : 'Người khác',
            replyMessage: reply,
            isLastMineMessage: false,
            searchQuery: '',
            onReply: () {},
            onReact: (_) {},
            onDelete: () {},
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> pumpConversations(
    WidgetTester tester, {
    required Size size,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const ConversationsScreen()),
    );
    await tester.pump();
  }

  Future<void> openConversation(
    WidgetTester tester, {
    String id = 'conversation_01',
  }) async {
    await tester.tap(find.byKey(ValueKey('conversation-$id')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
  }

  testWidgets('Conversations render search, filters and conversation list', (
    tester,
  ) async {
    await pumpConversations(tester, size: const Size(390, 844));

    expect(find.byKey(const ValueKey('conversations-screen')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('conversation-list-panel')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('conversation-search-field')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('conversation-conversation_01')),
      findsOneWidget,
    );
  });

  testWidgets('Desktop from 1400px renders three messaging panels', (
    tester,
  ) async {
    await pumpConversations(tester, size: const Size(1600, 1000));

    expect(
      find.byKey(const ValueKey('conversation-list-panel')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('chat-area-panel')), findsOneWidget);
    expect(find.byKey(const ValueKey('chat-info-panel')), findsOneWidget);
  });

  testWidgets('Desktop 900 to 1399 hides info panel', (tester) async {
    await pumpConversations(tester, size: const Size(1200, 900));

    expect(
      find.byKey(const ValueKey('conversation-list-panel')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('chat-area-panel')), findsOneWidget);
    expect(find.byKey(const ValueKey('chat-info-panel')), findsNothing);
  });

  testWidgets('Messaging mobile renders without overflow', (tester) async {
    await pumpConversations(tester, size: const Size(390, 844));

    expect(tester.takeException(), isNull);
  });

  testWidgets('Opening conversation on mobile pushes ChatScreen', (
    tester,
  ) async {
    await pumpConversations(tester, size: const Size(390, 844));
    await openConversation(tester);

    expect(find.byKey(const ValueKey('chat-screen')), findsOneWidget);
    expect(find.text('An Nhiên'), findsWidgets);
  });

  testWidgets('Sending text adds message immediately', (tester) async {
    await pumpConversations(tester, size: const Size(390, 844));
    await openConversation(tester);

    await tester.enterText(
      find.byKey(const ValueKey('chat-input-field')),
      'Tin nhắn mới từ test',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('chat-send-button')));
    await tester.pump();

    expect(find.text('Tin nhắn mới từ test'), findsOneWidget);
  });

  testWidgets('Conversation search filters by display name', (tester) async {
    await pumpConversations(tester, size: const Size(390, 844));

    await tester.enterText(
      find.byKey(const ValueKey('conversation-search-field')),
      'Gia Huy',
    );
    await tester.pump(const Duration(milliseconds: 350));

    expect(
      find.byKey(const ValueKey('conversation-conversation_02')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('conversation-conversation_01')),
      findsNothing,
    );
  });

  test('Selecting conversation marks unread count as read', () {
    final controller = ChatController();
    addTearDown(controller.dispose);
    final conversation = controller.conversations.first;
    expect(conversation.unreadCount, 3);

    controller.selectConversation(conversation.id);

    expect(conversation.unreadCount, 0);
  });

  test('Conversation preview matches its latest message', () {
    final controller = ChatController();
    addTearDown(controller.dispose);

    for (final conversation in controller.conversations) {
      final latestMessage = controller.messagesFor(conversation.id).last;
      expect(latestMessage.text, conversation.lastMessageText);
    }
  });

  testWidgets('Reply action displays reply preview above input', (
    tester,
  ) async {
    await pumpConversations(tester, size: const Size(390, 900));
    await openConversation(tester);

    await tester.longPress(
      find.byKey(const ValueKey('message-conversation_01_msg_08')),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(
      find.byKey(const ValueKey('message-action-reply-conversation_01_msg_08')),
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('chat-reply-preview')), findsOneWidget);
  });

  testWidgets('Short own reply bubble shrink-wraps on mobile', (tester) async {
    const viewport = Size(390, 844);
    await pumpReplyBubble(
      tester,
      size: viewport,
      isMine: true,
      messageText: 'Đồng ý',
      replyText: 'Đi nhé?',
    );

    final bubble = find.byKey(const ValueKey('message-bubble-reply'));
    final bubbleRect = tester.getRect(bubble);
    expect(bubbleRect.width, lessThan(viewport.width * .5));
    expect(bubbleRect.width, lessThanOrEqualTo(viewport.width * .7));
    expect(bubbleRect.right, closeTo(viewport.width, .01));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Long incoming reply respects max width on desktop', (
    tester,
  ) async {
    const viewport = Size(1200, 900);
    final longText = List.filled(
      20,
      'Nội dung dài cần tự động xuống dòng',
    ).join(' ');
    await pumpReplyBubble(
      tester,
      size: viewport,
      isMine: false,
      messageText: longText,
      replyText: longText,
    );

    final bubble = find.byKey(const ValueKey('message-bubble-reply'));
    final preview = find.byKey(const ValueKey('reply-preview-reply'));
    final previewText = tester.widget<Text>(
      find.descendant(of: preview, matching: find.byType(Text)),
    );
    final bubbleRect = tester.getRect(bubble);
    expect(bubbleRect.width, lessThanOrEqualTo(viewport.width * .7));
    expect(bubbleRect.left, 40);
    expect(previewText.maxLines, 2);
    expect(previewText.overflow, TextOverflow.ellipsis);
    expect(tester.takeException(), isNull);
  });

  test('message grouping requires same sender within five minutes', () {
    final first = groupedMessage('one', 'manh', 'Oh no', 0);
    final near = groupedMessage('two', 'manh', 'Call dc ko', 5);
    final late = groupedMessage('three', 'manh', 'Đi không', 11);
    final other = groupedMessage('four', 'other', 'Đi', 2);

    expect(areChatMessagesInSameGroup(first, near), isTrue);
    expect(areChatMessagesInSameGroup(first, late), isFalse);
    expect(areChatMessagesInSameGroup(first, other), isFalse);
  });

  testWidgets('same sender messages form one compact visual group', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final messages = [
      groupedMessage('one', 'manh', 'Oh no', 0),
      groupedMessage('two', 'manh', 'Call dc ko', 2),
      groupedMessage('three', 'manh', 'Đi không', 3),
      groupedMessage('four', 'manh', 'Ok', 4),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var index = 0; index < messages.length; index++)
                groupedBubble(
                  messages[index],
                  first: index == 0,
                  last: index == messages.length - 1,
                ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('message-sender-manh')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('message-sender-name-one')),
      findsOneWidget,
    );
    expect(find.text('Trần Trọng Mạnh'), findsOneWidget);
    expect(find.text('19:04'), findsOneWidget);
    expect(find.text('19:00'), findsNothing);
    final firstTop = tester.getTopLeft(
      find.byKey(const ValueKey('message-one')),
    );
    final lastBottom = tester.getBottomLeft(
      find.byKey(const ValueKey('message-four')),
    );
    expect(lastBottom.dy - firstTop.dy, lessThan(240));
    final firstBubble = tester.getRect(
      find.byKey(const ValueKey('message-bubble-one')),
    );
    final secondBubble = tester.getRect(
      find.byKey(const ValueKey('message-bubble-two')),
    );
    expect(secondBubble.top - firstBubble.bottom, inInclusiveRange(2, 4));
    expect(tester.takeException(), isNull);
  });

  testWidgets('different sender starts a new avatar and name group', (
    tester,
  ) async {
    final first = groupedMessage('one', 'manh', 'Ok', 0);
    final second = groupedMessage('two', 'other', 'Đi', 1);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Column(
            children: [
              groupedBubble(first, first: true, last: true),
              groupedBubble(second, first: true, last: true),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('message-sender-manh')), findsOneWidget);
    expect(find.byKey(const ValueKey('message-sender-other')), findsOneWidget);
    expect(find.text('Trần Trọng Mạnh'), findsOneWidget);
    expect(find.text('Nguyễn Văn A'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('consecutive own messages stay compact and right aligned', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final first = groupedMessage('mine-one', 'current', 'Đi không', 2);
    final second = groupedMessage('mine-two', 'current', 'Ok', 3);
    Widget ownBubble(
      ChatMessage message,
      bool firstInGroup,
      bool lastInGroup,
    ) => ChatMessageBubble(
      message: message,
      isMine: true,
      senderName: 'Bạn',
      replyMessage: null,
      isLastMineMessage: lastInGroup,
      isFirstInGroup: firstInGroup,
      isLastInGroup: lastInGroup,
      showSenderName: false,
      searchQuery: '',
      onReply: () {},
      onReact: (_) {},
      onDelete: () {},
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Column(
            children: [
              ownBubble(first, true, false),
              ownBubble(second, false, true),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    final firstRect = tester.getRect(
      find.byKey(const ValueKey('message-bubble-mine-one')),
    );
    final secondRect = tester.getRect(
      find.byKey(const ValueKey('message-bubble-mine-two')),
    );
    expect(firstRect.right, 390);
    expect(secondRect.right, 390);
    expect(secondRect.top - firstRect.bottom, inInclusiveRange(2, 4));
    expect(find.text('Bạn'), findsNothing);
    expect(find.byType(UserAvatar), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hover actions overlay without changing message height', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final message = groupedMessage('hover', 'manh', 'Call dc ko', 3);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: groupedBubble(message, first: true, last: true)),
      ),
    );
    await tester.pump();
    final item = find.byKey(const ValueKey('message-hover'));
    final heightBefore = tester.getSize(item).height;
    final bubbleBefore = tester.getRect(
      find.byKey(const ValueKey('message-bubble-hover')),
    );
    expect(
      find.byKey(const ValueKey('message-hover-actions-hover')),
      findsNothing,
    );

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer();
    await mouse.moveTo(tester.getCenter(item));
    await tester.pump();

    expect(
      find.byKey(const ValueKey('message-hover-actions-hover')),
      findsOneWidget,
    );
    expect(tester.getSize(item).height, heightBefore);
    expect(
      tester.getRect(find.byKey(const ValueKey('message-bubble-hover'))),
      bubbleBefore,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Reaction action toggles reaction on message', (tester) async {
    await pumpConversations(tester, size: const Size(390, 900));
    await openConversation(tester);

    await tester.longPress(
      find.byKey(const ValueKey('message-conversation_01_msg_08')),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(
      find.byKey(const ValueKey('message-reaction-conversation_01_msg_08-😂')),
    );
    await tester.pump();

    expect(
      find.byKey(const ValueKey('reaction-chip-conversation_01_msg_08-😂')),
      findsOneWidget,
    );
  });

  testWidgets('Delete action removes own local message', (tester) async {
    await pumpConversations(tester, size: const Size(390, 900));
    await openConversation(tester);

    await tester.longPress(
      find.byKey(const ValueKey('message-conversation_01_msg_07')),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(
      find.byKey(
        const ValueKey('message-action-delete-conversation_01_msg_07'),
      ),
    );
    await tester.pump();

    expect(
      find.byKey(const ValueKey('message-conversation_01_msg_07')),
      findsNothing,
    );
  });

  testWidgets('New conversation can be created for suggested user', (
    tester,
  ) async {
    await pumpConversations(tester, size: const Size(390, 844));

    await tester.tap(find.byKey(const ValueKey('new-conversation-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('new-conversation-search')),
      'Mai Phương',
    );
    await tester.pumpAndSettle();
    final newUser = find.byKey(const ValueKey('new-conversation-user-user_09'));
    await tester.ensureVisible(newUser);
    await tester.pumpAndSettle();
    await tester.tap(newUser);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('chat-screen')), findsOneWidget);
    expect(find.text('Mai Phương'), findsWidgets);
  });

  testWidgets('Conversation search shows empty result state', (tester) async {
    await pumpConversations(tester, size: const Size(390, 844));

    await tester.enterText(
      find.byKey(const ValueKey('conversation-search-field')),
      'không tồn tại 123',
    );
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Không tìm thấy cuộc trò chuyện'), findsOneWidget);
  });
}
