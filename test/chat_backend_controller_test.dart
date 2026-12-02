import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:social_commerce_app/core/api/api_client.dart';
import 'package:social_commerce_app/core/api/pagination_meta.dart';
import 'package:social_commerce_app/core/api/token_storage.dart';
import 'package:social_commerce_app/core/repositories/chat_repository.dart';
import 'package:social_commerce_app/core/repositories/media_repository.dart';
import 'package:social_commerce_app/core/repositories/repository_models.dart';
import 'package:social_commerce_app/data/chat_controller.dart';
import 'package:social_commerce_app/models/chat_message.dart';
import 'package:social_commerce_app/models/chat_user.dart';
import 'package:social_commerce_app/models/conversation.dart';
import 'package:social_commerce_app/models/media_asset.dart';
import 'package:social_commerce_app/services/chat_realtime_service.dart';
import 'package:social_commerce_app/screens/chat/chat_screen.dart';

void main() {
  test(
    'loads backend chat, paginates and deduplicates HTTP plus websocket',
    () async {
      final repository = _FakeChatRepository();
      final realtime = _FakeRealtime();
      final controller = ChatController.api(
        repository: repository,
        realtime: realtime,
        mediaRepository: _FakeMediaRepository(),
        currentUserId: 'me',
      );
      addTearDown(controller.dispose);

      await controller.initialize();
      expect(controller.conversations, hasLength(1));
      controller.selectConversation('conversation');
      await Future<void>.delayed(Duration.zero);
      expect(controller.messagesFor('conversation'), hasLength(1));

      controller.sendText('Tin thật');
      await Future<void>.delayed(Duration.zero);
      realtime.emit(
        ChatRealtimeEvent('message.sent', {
          'message': _FakeChatRepository.messageJson(
            'server-message',
            'Tin thật',
          ),
        }),
      );
      await Future<void>.delayed(Duration.zero);
      expect(
        controller
            .messagesFor('conversation')
            .where((item) => item.id == 'server-message'),
        hasLength(1),
      );

      await controller.loadOlderMessages();
      expect(repository.messageCalls, 2);
      expect(
        controller.messagesFor('conversation').map((item) => item.id).toSet(),
        containsAll(['old-message', 'initial', 'server-message']),
      );
    },
  );

  test(
    'typing event starts and automatically stops in controller state',
    () async {
      final repository = _FakeChatRepository();
      final realtime = _FakeRealtime();
      final controller = ChatController.api(
        repository: repository,
        realtime: realtime,
        mediaRepository: _FakeMediaRepository(),
        currentUserId: 'me',
      );
      addTearDown(controller.dispose);
      await controller.initialize();
      realtime.emit(
        const ChatRealtimeEvent('client-typing.started', {
          'conversation_id': 'conversation',
        }),
      );
      await Future<void>.delayed(Duration.zero);
      expect(controller.conversations.single.isTyping, isTrue);
      realtime.emit(
        const ChatRealtimeEvent('client-typing.stopped', {
          'conversation_id': 'conversation',
        }),
      );
      await Future<void>.delayed(Duration.zero);
      expect(controller.conversations.single.isTyping, isFalse);
      realtime.emit(
        const ChatRealtimeEvent('pusher_internal:subscription_succeeded', {
          'presence': {
            'ids': ['other'],
          },
        }),
      );
      await Future<void>.delayed(Duration.zero);
      expect(controller.userById('other').isOnline, isTrue);
    },
  );

  test('moves own message from sent to delivered and then seen', () async {
    final repository = _FakeChatRepository();
    final realtime = _FakeRealtime();
    final controller = ChatController.api(
      repository: repository,
      realtime: realtime,
      mediaRepository: _FakeMediaRepository(),
      currentUserId: 'me',
    );
    addTearDown(controller.dispose);
    await controller.initialize();
    controller.selectConversation('conversation');
    await Future<void>.delayed(Duration.zero);

    expect(controller.messageById('initial')?.status, MessageStatus.sent);
    realtime.emit(
      const ChatRealtimeEvent('conversation.delivered', {
        'conversation_id': 'conversation',
        'user_id': 'other',
        'last_delivered_message_id': 'initial',
      }),
    );
    await Future<void>.delayed(Duration.zero);
    expect(controller.messageById('initial')?.status, MessageStatus.delivered);

    realtime.emit(
      const ChatRealtimeEvent('conversation.read', {
        'conversation_id': 'conversation',
        'user_id': 'other',
        'last_read_message_id': 'initial',
      }),
    );
    await Future<void>.delayed(Duration.zero);
    expect(controller.messageById('initial')?.status, MessageStatus.seen);
  });

  test('deduplicates local typing and duplicate delivery events', () async {
    final repository = _FakeChatRepository();
    final realtime = _FakeRealtime();
    final controller = ChatController.api(
      repository: repository,
      realtime: realtime,
      mediaRepository: _FakeMediaRepository(),
      currentUserId: 'me',
    );
    addTearDown(controller.dispose);
    await controller.initialize();
    controller.selectConversation('conversation');
    await Future<void>.delayed(Duration.zero);

    controller.typingChanged('a');
    controller.typingChanged('ab');
    controller.typingChanged('abc');
    expect(realtime.typingStates, [true]);
    controller.typingChanged('');
    expect(realtime.typingStates, [true, false]);

    var notifications = 0;
    controller.addListener(() => notifications++);
    const delivered = ChatRealtimeEvent('conversation.delivered', {
      'conversation_id': 'conversation',
      'user_id': 'other',
      'last_delivered_message_id': 'initial',
    });
    realtime.emit(delivered);
    await Future<void>.delayed(Duration.zero);
    realtime.emit(delivered);
    await Future<void>.delayed(Duration.zero);
    expect(notifications, 1);
  });

  test(
    'subscribes every inbox conversation and updates unopened chat',
    () async {
      final repository = _FakeChatRepository(includeSecondConversation: true);
      final realtime = _FakeRealtime();
      final controller = ChatController.api(
        repository: repository,
        realtime: realtime,
        mediaRepository: _FakeMediaRepository(),
        currentUserId: 'me',
      );
      addTearDown(controller.dispose);
      await controller.initialize();
      expect(
        realtime.subscriptions,
        containsAll(['conversation', 'conversation-2']),
      );
      controller.selectConversation('conversation');
      await Future<void>.delayed(Duration.zero);

      realtime.emit(
        ChatRealtimeEvent('message.sent', {
          'message': _FakeChatRepository.messageJson(
            'incoming-other',
            'Tin realtime',
            conversationId: 'conversation-2',
            senderId: 'other-2',
          ),
        }),
      );
      await Future<void>.delayed(Duration.zero);

      expect(controller.messagesFor('conversation'), hasLength(1));
      expect(
        controller.messagesFor('conversation-2').single.id,
        'incoming-other',
      );
      final other = controller.conversations.firstWhere(
        (item) => item.id == 'conversation-2',
      );
      expect(other.lastMessageText, 'Tin realtime');
      expect(other.unreadCount, 1);
    },
  );

  test(
    'reconnect resubscribes, REST resyncs, and does not duplicate',
    () async {
      final repository = _FakeChatRepository();
      final realtime = _FakeRealtime();
      final controller = ChatController.api(
        repository: repository,
        realtime: realtime,
        mediaRepository: _FakeMediaRepository(),
        currentUserId: 'me',
      );
      addTearDown(controller.dispose);
      await controller.initialize();
      controller.selectConversation('conversation');
      await Future<void>.delayed(Duration.zero);
      expect(repository.messageCalls, 1);

      realtime.emitState(ChatConnectionState.failed);
      realtime.emitState(ChatConnectionState.connected);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(realtime.subscribeAllCalls, greaterThanOrEqualTo(2));
      expect(repository.messageCalls, 2);
      expect(
        controller.messagesFor('conversation').map((item) => item.id).toSet(),
        hasLength(2),
      );
    },
  );

  test(
    'sender is optimistic immediately and failed message can retry',
    () async {
      final repository = _FakeChatRepository()..failNextSend = true;
      final realtime = _FakeRealtime();
      final controller = ChatController.api(
        repository: repository,
        realtime: realtime,
        mediaRepository: _FakeMediaRepository(),
        currentUserId: 'me',
      );
      addTearDown(controller.dispose);
      await controller.initialize();
      controller.selectConversation('conversation');
      await Future<void>.delayed(Duration.zero);

      controller.sendText('Optimistic');
      expect(
        controller.messagesFor('conversation').last.status,
        MessageStatus.sending,
      );
      await Future<void>.delayed(Duration.zero);
      final failed = controller.messagesFor('conversation').last;
      expect(failed.status, MessageStatus.failed);

      controller.retryMessage(failed.id);
      await Future<void>.delayed(Duration.zero);
      expect(
        controller.messageById('server-message')?.status,
        MessageStatus.sent,
      );
    },
  );

  testWidgets('receiver UI renders message event without reload', (
    tester,
  ) async {
    final repository = _FakeChatRepository();
    final realtime = _FakeRealtime();
    final controller = ChatController.api(
      repository: repository,
      realtime: realtime,
      mediaRepository: _FakeMediaRepository(),
      currentUserId: 'me',
    );
    addTearDown(controller.dispose);
    await controller.initialize();
    await tester.pumpWidget(
      MaterialApp(
        home: ChatScreen(
          controller: controller,
          conversationId: 'conversation',
        ),
      ),
    );
    await tester.pump();

    realtime.emit(
      ChatRealtimeEvent('message.sent', {
        'message': _FakeChatRepository.messageJson(
          'receiver-event',
          'Không cần F5',
          senderId: 'other',
        ),
      }),
    );
    await tester.pumpAndSettle();

    expect(find.text('Không cần F5'), findsOneWidget);
  });
}

class _FakeRealtime extends ChatRealtimeService {
  _FakeRealtime()
    : super(
        ApiClient(
          tokenStorage: MemoryTokenStorage(),
          dio: Dio(),
          baseUrl: 'https://test.invalid',
        ),
      );
  final _eventController = StreamController<ChatRealtimeEvent>.broadcast();
  final _stateController = StreamController<ChatConnectionState>.broadcast();
  final Set<String> subscriptions = {};
  int subscribeAllCalls = 0;
  final List<bool> typingStates = [];
  @override
  Stream<ChatRealtimeEvent> get events => _eventController.stream;
  @override
  Stream<ChatConnectionState> get states => _stateController.stream;
  void emit(ChatRealtimeEvent event) => _eventController.add(event);
  void emitState(ChatConnectionState state) => _stateController.add(state);
  @override
  Future<void> connect() async {
    _stateController.add(ChatConnectionState.connected);
  }

  @override
  Future<void> subscribe(String conversationId) async {
    subscriptions.add(conversationId);
  }

  @override
  Future<void> subscribeAll(Iterable<String> conversationIds) async {
    subscribeAllCalls++;
    subscriptions.addAll(conversationIds);
  }

  @override
  void unsubscribe(String conversationId) {}
  @override
  void sendTyping(
    String conversationId, {
    required bool started,
    String? userId,
    String? displayName,
  }) {
    typingStates.add(started);
  }

  @override
  Future<void> disconnect() async {}
  @override
  Future<void> dispose() async {
    await _eventController.close();
    await _stateController.close();
  }
}

class _FakeChatRepository implements ChatRepository {
  _FakeChatRepository({this.includeSecondConversation = false});

  final bool includeSecondConversation;
  bool failNextSend = false;
  int messageCalls = 0;
  final user = const ChatUser(
    id: 'other',
    displayName: 'Bạn chat',
    username: 'ban.chat',
  );
  Conversation get conversation => Conversation(
    id: 'conversation',
    participantId: 'other',
    lastMessageText: 'Chào',
    lastMessageAt: DateTime(2026),
    members: [
      const ChatUser(id: 'me', displayName: 'Me', username: 'me'),
      user,
    ],
  );
  Conversation get secondConversation => Conversation(
    id: 'conversation-2',
    participantId: 'other-2',
    lastMessageText: 'Cũ',
    lastMessageAt: DateTime(2025),
    members: const [
      ChatUser(id: 'me', displayName: 'Me', username: 'me'),
      ChatUser(id: 'other-2', displayName: 'Other 2', username: 'other2'),
    ],
  );
  static Map<String, dynamic> messageJson(
    String id,
    String content, {
    String conversationId = 'conversation',
    String senderId = 'me',
  }) => {
    'id': id,
    'conversation_id': conversationId,
    'sender': {'id': senderId},
    'type': 'text',
    'content': content,
    'reply_to': null,
    'reactions': [],
    'is_deleted': false,
    'created_at': '2026-08-24T10:00:00Z',
  };
  @override
  Future<PaginatedResult<Conversation>> getConversations({
    String? cursor,
  }) async => PaginatedResult(
    items: [conversation, if (includeSecondConversation) secondConversation],
    meta: const PaginationMeta(hasMore: false),
  );
  @override
  Future<List<ChatUser>> searchUsers({String query = ''}) async => [user];
  @override
  Future<Conversation> createConversation(String userId) async => conversation;
  @override
  Future<Conversation> getConversation(String conversationId) async =>
      conversation;
  @override
  Future<Conversation> createGroup(
    String name,
    List<String> memberIds, {
    String? description,
    String? mediaId,
  }) async => conversation;
  @override
  Future<Conversation> updateGroup(
    String conversationId, {
    String? name,
    String? description,
    String? mediaId,
  }) async => conversation;
  @override
  Future<Conversation> addGroupMembers(
    String conversationId,
    List<String> userIds,
  ) async => conversation;
  @override
  Future<void> removeGroupMember(String conversationId, String userId) async {}
  @override
  Future<void> leaveGroup(String conversationId) async {}
  @override
  Future<Conversation> transferGroupOwner(
    String conversationId,
    String userId,
  ) async => conversation;
  @override
  Future<Conversation> setGroupAdmin(
    String conversationId,
    String userId, {
    required bool enabled,
  }) async => conversation;
  @override
  Future<PaginatedResult<ChatMessage>> getMessages(
    String conversationId, {
    String? cursor,
  }) async {
    messageCalls++;
    return PaginatedResult(
      items: [
        ChatMessage.fromJson(
          messageJson(
            messageCalls == 1 ? 'initial' : 'old-message',
            messageCalls == 1 ? 'Chào' : 'Cũ',
          ),
        ),
      ],
      meta: PaginationMeta(
        nextCursor: messageCalls == 1 ? 'next' : null,
        hasMore: messageCalls == 1,
      ),
    );
  }

  @override
  Future<ChatMessage> sendMessage(
    String conversationId,
    SendMessageInput input,
  ) async {
    if (failNextSend) {
      failNextSend = false;
      throw StateError('network failed');
    }
    return ChatMessage.fromJson(
      messageJson('server-message', input.content ?? ''),
    );
  }

  @override
  Future<void> markAsRead(String conversationId, String lastMessageId) async {}
  @override
  Future<void> markAsDelivered(
    String conversationId,
    String lastMessageId,
  ) async {}
  @override
  Future<void> deleteMessage(String messageId) async {}
  @override
  Future<ChatMessage> addReaction(String messageId, String reaction) async =>
      ChatMessage.fromJson(messageJson(messageId, ''));
  @override
  Future<void> removeReaction(String messageId, String reaction) async {}
}

class _FakeMediaRepository implements MediaRepository {
  @override
  Future<MediaAsset> uploadImage(
    XFile file, {
    UploadProgress? onProgress,
  }) async => const MediaAsset(
    id: 'media',
    url: 'https://example.com/image.jpg',
    type: MediaType.image,
  );
  @override
  Future<MediaAsset> uploadVideo(
    XFile file, {
    UploadProgress? onProgress,
  }) async => const MediaAsset(
    id: 'media',
    url: 'https://example.com/video.mp4',
    type: MediaType.video,
  );
}
