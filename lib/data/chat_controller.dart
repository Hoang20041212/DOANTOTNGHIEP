import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../core/repositories/chat_repository.dart';
import '../core/repositories/media_repository.dart';
import '../core/repositories/repository_models.dart';
import '../models/chat_message.dart';
import '../models/chat_user.dart';
import '../models/conversation.dart';
import '../services/chat_realtime_service.dart';
import 'chat_mock_data.dart';

class ChatController extends ChangeNotifier {
  ChatController()
    : _repository = null,
      _realtime = null,
      _mediaRepository = null,
      currentUserId = ChatMockData.currentUserId,
      _users = List.of(ChatMockData.users),
      _conversations = ChatMockData.createConversations(),
      _messages = ChatMockData.createMessages();

  ChatController.api({
    required ChatRepository repository,
    required ChatRealtimeService realtime,
    required this.currentUserId,
    required MediaRepository mediaRepository,
  }) : _repository = repository,
       _realtime = realtime,
       _mediaRepository = mediaRepository,
       _users = [],
       _conversations = [],
       _messages = [];

  final ChatRepository? _repository;
  final ChatRealtimeService? _realtime;
  final MediaRepository? _mediaRepository;
  final List<ChatUser> _users;
  final List<Conversation> _conversations;
  final List<ChatMessage> _messages;
  final Map<String, String?> _messageCursors = {};
  final Set<String> _hasMoreMessages = {};
  StreamSubscription<ChatRealtimeEvent>? _eventSubscription;
  StreamSubscription<ChatConnectionState>? _stateSubscription;
  Timer? _typingTimer;
  bool _localTypingStarted = false;
  String? _localTypingConversationId;
  final Map<String, Timer> _remoteTypingTimers = {};
  final Set<String> _openingConversations = {};
  int _localIdCounter = 0;
  int _successfulConnections = 0;
  bool _needsRealtimeRecovery = false;

  final String currentUserId;
  String? selectedConversationId;
  ChatMessage? replyingTo;
  bool isLoading = false;
  bool isLoadingMessages = false;
  String? errorMessage;
  ChatConnectionState connectionState = ChatConnectionState.disconnected;
  bool get usesRealtime => _realtime != null;

  UnmodifiableListView<ChatUser> get users => UnmodifiableListView(_users);
  UnmodifiableListView<Conversation> get conversations =>
      UnmodifiableListView(_conversations);
  Conversation? get selectedConversation =>
      _findConversation(selectedConversationId);
  ChatUser? get selectedUser => selectedConversation == null
      ? null
      : selectedConversation!.isGroup
      ? null
      : userById(selectedConversation!.participantId);

  Future<void> initialize() async {
    final repository = _repository;
    final realtime = _realtime;
    if (repository == null || realtime == null) return;
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    _eventSubscription ??= realtime.events.listen(_onRealtimeEvent);
    _stateSubscription ??= realtime.states.listen((state) {
      if (connectionState == state) return;
      connectionState = state;
      notifyListeners();
      if (state == ChatConnectionState.failed) {
        _needsRealtimeRecovery = true;
      }
      if (state == ChatConnectionState.connected) {
        final shouldRecover =
            _successfulConnections > 0 || _needsRealtimeRecovery;
        _successfulConnections++;
        _needsRealtimeRecovery = false;
        if (shouldRecover) unawaited(_resyncAfterReconnect());
      }
    });
    try {
      final results = await Future.wait<Object>([
        repository.getConversations(),
        repository.searchUsers(),
      ]);
      _replaceConversations(
        (results[0] as PaginatedResult<Conversation>).items,
      );
      _replaceUsers(results[1] as List<ChatUser>);
      await _markListedMessagesDelivered();
      await realtime.subscribeAll(_conversations.map((item) => item.id));
      await realtime.connect();
    } catch (error) {
      errorMessage = _safeChatError('Không thể tải trò chuyện', error);
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> refresh() async {
    final repository = _repository;
    if (repository == null) return;
    try {
      final incoming = (await repository.getConversations()).items;
      _replaceConversations(incoming);
      await _syncSubscriptions(incoming);
      await _markListedMessagesDelivered();
      notifyListeners();
    } catch (error) {
      errorMessage = _safeChatError('Không thể làm mới trò chuyện', error);
      notifyListeners();
    }
  }

  Conversation? _findConversation(String? id) {
    if (id == null) return null;
    for (final item in _conversations) {
      if (item.id == id) return item;
    }
    return null;
  }

  ChatUser userById(String id) => _users.firstWhere(
    (user) => user.id == id,
    orElse: () =>
        ChatUser(id: id, displayName: 'Người dùng Lume', username: '@lume'),
  );
  List<ChatMessage> messagesFor(String conversationId) =>
      _messages
          .where((message) => message.conversationId == conversationId)
          .toList()
        ..sort((a, b) => a.sentAt.compareTo(b.sentAt));
  ChatMessage? messageById(String? id) {
    if (id == null) return null;
    for (final message in _messages) {
      if (message.id == id) return message;
      if (message.replyTo?.id == id) return message.replyTo;
    }
    return null;
  }

  List<Conversation> searchConversations(
    String keyword, {
    bool unread = false,
  }) {
    final query = keyword.trim().toLowerCase();
    return _conversations.where((conversation) {
      if (unread && conversation.unreadCount == 0) return false;
      final user = userById(conversation.participantId);
      return query.isEmpty ||
          '${conversation.displayName} ${user.displayName} ${user.username} ${conversation.lastMessageText}'
              .toLowerCase()
              .contains(query);
    }).toList()..sort((a, b) => b.lastMessageAt.compareTo(a.lastMessageAt));
  }

  List<ChatMessage> searchMessages(String conversationId, String keyword) {
    final query = keyword.trim().toLowerCase();
    return messagesFor(conversationId)
        .where(
          (message) =>
              query.isEmpty ||
              (message.text ?? '').toLowerCase().contains(query),
        )
        .toList();
  }

  void selectConversation(String conversationId) {
    if (selectedConversationId == conversationId) {
      final current = _findConversation(conversationId);
      if (current != null && current.unreadCount != 0) {
        current.unreadCount = 0;
        notifyListeners();
      }
      return;
    }
    _stopLocalTyping();
    selectedConversationId = conversationId;
    replyingTo = null;
    final conversation = selectedConversation;
    if (conversation != null) conversation.unreadCount = 0;
    notifyListeners();
    if (_repository != null) unawaited(_openConversation(conversationId));
  }

  Future<void> openConversationById(String conversationId) async {
    final repository = _repository;
    if (_findConversation(conversationId) == null && repository != null) {
      final conversation = await repository.getConversation(conversationId);
      _conversations.insert(0, conversation);
      await _realtime?.subscribe(conversationId);
    }
    selectConversation(conversationId);
  }

  Future<void> _openConversation(String id) async {
    if (!_openingConversations.add(id)) return;
    isLoadingMessages = true;
    notifyListeners();
    try {
      await _realtime!.subscribe(id);
      final page = await _repository!.getMessages(id);
      _messages.removeWhere((message) => message.conversationId == id);
      _mergeMessages(page.items);
      _applyDeliveryStatuses(id);
      _messageCursors[id] = page.meta.nextCursor;
      if (page.meta.hasMore) {
        _hasMoreMessages.add(id);
      } else {
        _hasMoreMessages.remove(id);
      }
      await _markLatestRead(id);
    } catch (error) {
      errorMessage = _safeChatError('Không thể tải tin nhắn', error);
    } finally {
      _openingConversations.remove(id);
      isLoadingMessages = false;
      notifyListeners();
    }
  }

  Future<void> loadOlderMessages() async {
    final id = selectedConversationId;
    if (id == null || !_hasMoreMessages.contains(id) || isLoadingMessages) {
      return;
    }
    isLoadingMessages = true;
    notifyListeners();
    try {
      final page = await _repository!.getMessages(
        id,
        cursor: _messageCursors[id],
      );
      _mergeMessages(page.items);
      _messageCursors[id] = page.meta.nextCursor;
      if (!page.meta.hasMore) _hasMoreMessages.remove(id);
    } finally {
      isLoadingMessages = false;
      notifyListeners();
    }
  }

  void setReply(ChatMessage message) {
    replyingTo = message;
    notifyListeners();
  }

  void cancelReply() {
    replyingTo = null;
    notifyListeners();
  }

  void sendText(String text) {
    final content = text.trim();
    final id = selectedConversationId;
    if (content.isEmpty || id == null) return;
    if (_repository == null) {
      _mockSend(
        ChatMessage(
          id: _newMessageId(),
          conversationId: id,
          senderId: currentUserId,
          type: ChatMessageType.text,
          text: content,
          sentAt: DateTime.now(),
          replyToMessageId: replyingTo?.id,
          status: MessageStatus.sent,
        ),
      );
      return;
    }
    final temporary = ChatMessage(
      id: _newMessageId(),
      conversationId: id,
      senderId: currentUserId,
      type: ChatMessageType.text,
      text: content,
      sentAt: DateTime.now(),
      replyToMessageId: replyingTo?.id,
      replyTo: replyingTo,
      status: MessageStatus.sending,
    );
    _messages.add(temporary);
    replyingTo = null;
    _updateConversation(temporary);
    notifyListeners();
    unawaited(
      _send(
        id,
        temporary,
        SendMessageInput(
          type: 'text',
          content: content,
          replyToMessageId: temporary.replyToMessageId,
        ),
      ),
    );
  }

  Future<void> sendImage() async {
    final id = selectedConversationId;
    if (id == null) return;
    if (_repository == null) {
      _mockSend(
        ChatMessage(
          id: _newMessageId(),
          conversationId: id,
          senderId: currentUserId,
          type: ChatMessageType.image,
          imageUrl: ChatMockData.sharedMediaUrls.last,
          sentAt: DateTime.now(),
          status: MessageStatus.sent,
        ),
      );
      return;
    }
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 90,
    );
    if (file == null) return;
    try {
      final media = await _mediaRepository!.uploadImage(file);
      final message = await _repository.sendMessage(
        id,
        SendMessageInput(
          type: 'image',
          mediaId: media.id,
          replyToMessageId: replyingTo?.id,
        ),
      );
      _mergeMessages([message]);
      _updateConversation(message);
      replyingTo = null;
      notifyListeners();
    } catch (error) {
      errorMessage = _safeChatError('Không thể gửi tin nhắn', error);
      notifyListeners();
    }
  }

  Future<void> _send(
    String id,
    ChatMessage temporary,
    SendMessageInput input,
  ) async {
    try {
      final server = await _repository!.sendMessage(id, input);
      _messages.removeWhere((message) => message.id == temporary.id);
      _mergeMessages([server]);
      _updateConversation(server);
    } catch (error) {
      _safeChatError('Không thể gửi tin nhắn', error);
      _replaceMessage(
        temporary.id,
        _copy(temporary, status: MessageStatus.failed),
      );
    }
    notifyListeners();
  }

  void retryMessage(String messageId) {
    final message = messageById(messageId);
    if (message == null ||
        message.status != MessageStatus.failed ||
        message.type != ChatMessageType.text ||
        _repository == null) {
      return;
    }
    final sending = _copy(message, status: MessageStatus.sending);
    _replaceMessage(message.id, sending);
    notifyListeners();
    unawaited(
      _send(
        message.conversationId,
        sending,
        SendMessageInput(
          type: 'text',
          content: message.text,
          replyToMessageId: message.replyToMessageId,
        ),
      ),
    );
  }

  void _mockSend(ChatMessage message) {
    _messages.add(message);
    _updateConversation(message);
    final conversation = _findConversation(message.conversationId);
    if (conversation != null && message.senderId == currentUserId) {
      conversation.lastMessageText = message.type == ChatMessageType.image
          ? 'Bạn đã gửi một ảnh'
          : 'Bạn: ${message.text ?? ''}';
    }
    replyingTo = null;
    notifyListeners();
  }

  void toggleReaction(String messageId, String emoji) {
    final message = messageById(messageId);
    if (message == null) return;
    final removing = message.reactions.contains(emoji);
    if (removing) {
      message.reactions.remove(emoji);
    } else {
      message.reactions.clear();
      message.reactions.add(emoji);
    }
    notifyListeners();
    if (_repository != null) {
      unawaited(
        removing
            ? _repository.removeReaction(messageId, emoji)
            : _repository.addReaction(messageId, emoji).then((updated) {
                _replaceMessage(messageId, updated);
                notifyListeners();
              }),
      );
    }
  }

  void deleteMessage(String messageId) {
    final message = messageById(messageId);
    if (message == null || message.senderId != currentUserId) return;
    if (_repository == null) {
      _messages.removeWhere((item) => item.id == messageId);
      notifyListeners();
      return;
    }
    unawaited(
      _repository.deleteMessage(messageId).then((_) {
        _replaceMessage(
          messageId,
          _copy(message, text: 'Tin nhắn đã bị xóa', isDeleted: true),
        );
        notifyListeners();
      }),
    );
  }

  Future<String> createOrOpenConversation(ChatUser user) async {
    final existing = _conversations
        .where((item) => item.participantId == user.id)
        .firstOrNull;
    if (existing != null) {
      selectConversation(existing.id);
      return existing.id;
    }
    if (_repository == null) {
      final conversation = Conversation(
        id: 'conversation_local_${DateTime.now().microsecondsSinceEpoch}',
        participantId: user.id,
        lastMessageText: 'Cuộc trò chuyện mới',
        lastMessageAt: DateTime.now(),
      );
      _conversations.insert(0, conversation);
      selectedConversationId = conversation.id;
      notifyListeners();
      return conversation.id;
    }
    final conversation = await _repository.createConversation(user.id);
    _replaceConversations([conversation, ..._conversations]);
    await _realtime?.subscribe(conversation.id);
    selectConversation(conversation.id);
    return conversation.id;
  }

  Future<String> createGroup(String name, List<String> memberIds) async {
    if (_repository == null) {
      final members = _users
          .where((user) => memberIds.contains(user.id))
          .toList();
      final conversation = Conversation(
        id: 'group_local_${DateTime.now().microsecondsSinceEpoch}',
        participantId: members.isEmpty ? '' : members.first.id,
        lastMessageText: 'Nhóm vừa được tạo',
        lastMessageAt: DateTime.now(),
        isGroup: true,
        name: name.trim(),
        members: members,
        memberCount: members.length + 1,
        currentUserRole: 'owner',
      );
      _conversations.insert(0, conversation);
      selectedConversationId = conversation.id;
      notifyListeners();
      return conversation.id;
    }
    final conversation = await _repository.createGroup(name.trim(), memberIds);
    _upsertConversation(conversation);
    await _realtime?.subscribe(conversation.id);
    selectConversation(conversation.id);
    return conversation.id;
  }

  Future<void> renameGroup(String conversationId, String name) async {
    final updated = await _repository?.updateGroup(conversationId, name: name);
    if (updated != null) _upsertConversation(updated);
    notifyListeners();
  }

  Future<void> updateGroupAvatar(String conversationId) async {
    if (_repository == null || _mediaRepository == null) return;
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 88,
    );
    if (file == null) return;
    try {
      final media = await _mediaRepository.uploadImage(file);
      _upsertConversation(
        await _repository.updateGroup(conversationId, mediaId: media.id),
      );
      notifyListeners();
    } catch (error) {
      errorMessage = _safeChatError('Không thể cập nhật ảnh nhóm', error);
      notifyListeners();
    }
  }

  Future<void> addGroupMembers(
    String conversationId,
    List<String> userIds,
  ) async {
    final updated = await _repository?.addGroupMembers(conversationId, userIds);
    if (updated != null) _upsertConversation(updated);
    notifyListeners();
  }

  Future<void> removeGroupMember(String conversationId, String userId) async {
    await _repository?.removeGroupMember(conversationId, userId);
    await refreshConversation(conversationId);
  }

  Future<void> setGroupAdmin(
    String conversationId,
    String userId, {
    required bool enabled,
  }) async {
    final updated = await _repository?.setGroupAdmin(
      conversationId,
      userId,
      enabled: enabled,
    );
    if (updated != null) _upsertConversation(updated);
    notifyListeners();
  }

  Future<void> transferGroupOwner(String conversationId, String userId) async {
    final updated = await _repository?.transferGroupOwner(
      conversationId,
      userId,
    );
    if (updated != null) _upsertConversation(updated);
    notifyListeners();
  }

  Future<void> leaveGroup(String conversationId) async {
    await _repository?.leaveGroup(conversationId);
    _realtime?.unsubscribe(conversationId);
    _conversations.removeWhere((item) => item.id == conversationId);
    _messages.removeWhere((item) => item.conversationId == conversationId);
    if (selectedConversationId == conversationId) selectedConversationId = null;
    notifyListeners();
  }

  Future<void> refreshConversation(String conversationId) async {
    if (_repository == null) return;
    try {
      _upsertConversation(await _repository.getConversation(conversationId));
      notifyListeners();
    } catch (error) {
      _safeChatError('Không thể làm mới cuộc trò chuyện', error);
      _conversations.removeWhere((item) => item.id == conversationId);
      if (selectedConversationId == conversationId) {
        selectedConversationId = null;
      }
      _realtime?.unsubscribe(conversationId);
      notifyListeners();
    }
  }

  void typingChanged(String value) {
    final id = selectedConversationId;
    if (id == null || _realtime == null) return;
    if (value.trim().isEmpty) {
      _typingTimer?.cancel();
      _stopLocalTyping();
      return;
    }
    if (!_localTypingStarted || _localTypingConversationId != id) {
      _stopLocalTyping();
      _realtime.sendTyping(
        id,
        started: true,
        userId: currentUserId,
        displayName: userById(currentUserId).displayName,
      );
      _localTypingStarted = true;
      _localTypingConversationId = id;
    }
    _typingTimer?.cancel();
    _typingTimer = Timer(const Duration(seconds: 2), _stopLocalTyping);
  }

  void _stopLocalTyping() {
    _typingTimer?.cancel();
    final id = _localTypingConversationId;
    if (_localTypingStarted && id != null) {
      _realtime?.sendTyping(
        id,
        started: false,
        userId: currentUserId,
        displayName: userById(currentUserId).displayName,
      );
    }
    _localTypingStarted = false;
    _localTypingConversationId = null;
  }

  void _onRealtimeEvent(ChatRealtimeEvent event) {
    final data = event.data;
    var changed = false;
    if (event.name == 'message.sent' && data['message'] is Map) {
      final message = ChatMessage.fromJson(
        Map<String, dynamic>.from(data['message'] as Map),
      );
      final previous = messageById(message.id);
      final alreadyHadMessage = previous != null;
      changed = previous == null || !_sameMessage(previous, message);
      _mergeMessages([message]);
      if (changed) _updateConversation(message);
      if (message.senderId != currentUserId) {
        unawaited(
          _markLatestDelivered(message.conversationId, message.id).then((_) {
            if (message.conversationId == selectedConversationId) {
              return _markLatestRead(message.conversationId);
            }
          }),
        );
      }
      if (!alreadyHadMessage &&
          message.senderId != currentUserId &&
          message.conversationId != selectedConversationId) {
        final c = _findConversation(message.conversationId);
        if (c != null) c.unreadCount++;
      }
    } else if (event.name == 'realtime.subscription_failed') {
      const error = 'Không thể kết nối realtime cho cuộc trò chuyện.';
      changed = errorMessage != error;
      errorMessage = error;
    } else if (event.name == 'message.reaction.updated' &&
        data['message'] is Map) {
      final message = ChatMessage.fromJson(
        Map<String, dynamic>.from(data['message'] as Map),
      );
      final previous = messageById(message.id);
      changed = previous != null && !_sameMessage(previous, message);
      if (changed) _replaceMessage(message.id, message);
    } else if (event.name == 'message.deleted') {
      final id = data['message_id']?.toString();
      final old = messageById(id);
      if (id != null && old != null && !old.isDeleted) {
        changed = true;
        _replaceMessage(
          id,
          _copy(old, text: 'Tin nhắn đã bị xóa', isDeleted: true),
        );
      }
    } else if (event.name == 'conversation.read' &&
        data['user_id']?.toString() != currentUserId) {
      final conversation = _findConversation(
        data['conversation_id']?.toString(),
      );
      if (conversation != null) {
        final readId = data['last_read_message_id']?.toString();
        changed = conversation.otherLastReadMessageId != readId;
        final readerId = data['user_id']?.toString();
        final memberIndex = conversation.members.indexWhere(
          (member) => member.id == readerId,
        );
        if (memberIndex >= 0) {
          final member = conversation.members[memberIndex];
          conversation.members[memberIndex] = ChatUser(
            id: member.id,
            displayName: member.displayName,
            username: member.username,
            avatarUrl: member.avatarUrl,
            isOnline: member.isOnline,
            lastActive: member.lastActive,
            role: member.role,
            lastReadMessageId: readId,
          );
        }
        conversation.otherLastReadMessageId = readId;
        conversation.otherLastDeliveredMessageId =
            conversation.otherLastReadMessageId;
        _applyDeliveryStatuses(conversation.id);
      }
    } else if (event.name == 'conversation.delivered' &&
        data['user_id']?.toString() != currentUserId) {
      final conversation = _findConversation(
        data['conversation_id']?.toString(),
      );
      if (conversation != null) {
        final deliveredId = data['last_delivered_message_id']?.toString();
        changed = conversation.otherLastDeliveredMessageId != deliveredId;
        if (changed) {
          conversation.otherLastDeliveredMessageId = deliveredId;
          _applyDeliveryStatuses(conversation.id);
        }
      }
    } else if (event.name == 'conversation.updated') {
      final id = data['conversation_id']?.toString();
      if (id != null) unawaited(refreshConversation(id));
    } else if (event.name == 'client-typing.started' ||
        event.name == 'client-typing.stopped') {
      final conversation = _findConversation(
        data['conversation_id']?.toString(),
      );
      if (conversation != null) {
        final userId = data['user_id']?.toString();
        final timerKey = '${conversation.id}:$userId';
        _remoteTypingTimers.remove(timerKey)?.cancel();
        if (userId != null && userId != currentUserId) {
          if (event.name.endsWith('started')) {
            final label =
                data['display_name']?.toString() ??
                userById(userId).displayName;
            changed = conversation.typingUsers[userId] != label;
            conversation.typingUsers[userId] = label;
            _remoteTypingTimers[timerKey] = Timer(
              const Duration(seconds: 3),
              () {
                final removed = conversation.typingUsers.remove(userId) != null;
                conversation.isTyping = conversation.typingUsers.isNotEmpty;
                _remoteTypingTimers.remove(timerKey);
                if (removed) notifyListeners();
              },
            );
          } else {
            changed = conversation.typingUsers.remove(userId) != null;
          }
          conversation.isTyping = conversation.typingUsers.isNotEmpty;
        } else if (userId == null) {
          final next = event.name.endsWith('started');
          changed = conversation.isTyping != next;
          conversation.isTyping = next;
          _remoteTypingTimers[timerKey] = Timer(const Duration(seconds: 3), () {
            if (!conversation.isTyping) return;
            conversation.isTyping = false;
            notifyListeners();
          });
        }
      }
    } else if (event.name == 'pusher_internal:member_added' ||
        event.name == 'pusher_internal:member_removed') {
      final userId = (data['user_id'] ?? (data['user_info'] as Map?)?['id'])
          ?.toString();
      changed = _setUserOnline(userId, event.name.endsWith('member_added'));
    } else if (event.name == 'pusher_internal:subscription_succeeded' &&
        data['presence'] is Map) {
      final presence = Map<String, dynamic>.from(data['presence'] as Map);
      final ids = (presence['ids'] as List? ?? const [])
          .map((item) => item.toString())
          .toSet();
      for (final user in List<ChatUser>.of(_users)) {
        changed = _setUserOnline(user.id, ids.contains(user.id)) || changed;
      }
    }
    if (changed) notifyListeners();
  }

  bool _sameMessage(ChatMessage a, ChatMessage b) {
    return a.id == b.id &&
        a.conversationId == b.conversationId &&
        a.senderId == b.senderId &&
        a.type == b.type &&
        a.text == b.text &&
        a.imageUrl == b.imageUrl &&
        a.replyToMessageId == b.replyToMessageId &&
        a.status == b.status &&
        a.isDeleted == b.isDeleted &&
        setEquals(a.reactions, b.reactions);
  }

  Future<void> _markLatestRead(String conversationId) async {
    final messages = messagesFor(conversationId);
    if (messages.isEmpty) return;
    await _repository!.markAsRead(conversationId, messages.last.id);
    final conversation = _findConversation(conversationId);
    if (conversation != null) conversation.unreadCount = 0;
  }

  Future<void> _markLatestDelivered(String conversationId, String messageId) =>
      _repository!.markAsDelivered(conversationId, messageId);

  Future<void> _markListedMessagesDelivered() async {
    final pending = _conversations
        .where((conversation) {
          final last = conversation.lastMessage;
          return last != null && last.senderId != currentUserId;
        })
        .map((conversation) {
          return _markLatestDelivered(
            conversation.id,
            conversation.lastMessage!.id,
          );
        });
    await Future.wait(
      pending.map((operation) async {
        try {
          await operation;
        } catch (_) {}
      }),
    );
  }

  void _mergeMessages(Iterable<ChatMessage> incoming) {
    for (final message in incoming) {
      final index = _messages.indexWhere((item) => item.id == message.id);
      if (index < 0) {
        _messages.add(message);
      } else {
        _messages[index] = message;
      }
    }
  }

  void _replaceMessage(String id, ChatMessage message) {
    final index = _messages.indexWhere((item) => item.id == id);
    if (index >= 0) _messages[index] = message;
  }

  void _replaceConversations(List<Conversation> incoming) {
    final unique = <String, Conversation>{
      for (final item in incoming) item.id: item,
    };
    _conversations
      ..clear()
      ..addAll(unique.values);
    for (final item in _conversations) {
      for (final member in item.members) {
        if (_users.every((user) => user.id != member.id)) _users.add(member);
      }
    }
  }

  Future<void> _syncSubscriptions(List<Conversation> conversations) async {
    final realtime = _realtime;
    if (realtime == null) return;
    final ids = conversations.map((item) => item.id).toSet();
    for (final stale in realtime.wantedConversationIds.difference(ids)) {
      realtime.unsubscribe(stale);
    }
    await realtime.subscribeAll(ids);
  }

  Future<void> _resyncAfterReconnect() async {
    final repository = _repository;
    if (repository == null) return;
    try {
      final conversations = (await repository.getConversations()).items;
      _replaceConversations(conversations);
      await _syncSubscriptions(conversations);
      final selectedId = selectedConversationId;
      if (selectedId != null && _findConversation(selectedId) != null) {
        final page = await repository.getMessages(selectedId);
        _mergeMessages(page.items);
        _messageCursors[selectedId] = page.meta.nextCursor;
        if (page.meta.hasMore) {
          _hasMoreMessages.add(selectedId);
        } else {
          _hasMoreMessages.remove(selectedId);
        }
        await _markLatestRead(selectedId);
      }
      await _markListedMessagesDelivered();
      errorMessage = null;
      notifyListeners();
    } catch (error) {
      errorMessage = _safeChatError('Không thể đồng bộ trò chuyện', error);
      notifyListeners();
    }
  }

  void _upsertConversation(Conversation conversation) {
    final index = _conversations.indexWhere(
      (item) => item.id == conversation.id,
    );
    if (index < 0) {
      _conversations.insert(0, conversation);
    } else {
      _conversations[index] = conversation;
    }
    for (final member in conversation.members) {
      final userIndex = _users.indexWhere((item) => item.id == member.id);
      if (userIndex < 0) {
        _users.add(member);
      } else {
        _users[userIndex] = member;
      }
    }
  }

  void _replaceUsers(List<ChatUser> incoming) {
    final existing = {for (final user in _users) user.id: user};
    for (final user in incoming) {
      existing[user.id] = user;
    }
    _users
      ..clear()
      ..addAll(existing.values);
  }

  bool _setUserOnline(String? userId, bool isOnline) {
    final index = _users.indexWhere((item) => item.id == userId);
    if (index < 0) return false;
    final user = _users[index];
    if (user.isOnline == isOnline) return false;
    _users[index] = ChatUser(
      id: user.id,
      displayName: user.displayName,
      username: user.username,
      avatarUrl: user.avatarUrl,
      isOnline: isOnline,
      lastActive: user.lastActive,
      role: user.role,
      lastReadMessageId: user.lastReadMessageId,
    );
    return true;
  }

  void _updateConversation(ChatMessage message) {
    final conversation = _findConversation(message.conversationId);
    if (conversation != null) {
      conversation.lastMessage = message;
      final preview = message.text ?? 'Đã gửi một ảnh';
      final senderName =
          message.senderName ?? userById(message.senderId).displayName;
      conversation.lastMessageText =
          conversation.isGroup && message.type != ChatMessageType.system
          ? '$senderName: $preview'
          : preview;
      conversation.lastMessageAt = message.sentAt;
      conversation.isTyping = false;
      conversation.typingUsers.clear();
    }
  }

  void _applyDeliveryStatuses(String conversationId) {
    final conversation = _findConversation(conversationId);
    if (conversation == null) return;
    for (final message in List<ChatMessage>.of(_messages)) {
      if (message.conversationId != conversationId ||
          message.senderId != currentUserId ||
          message.id.startsWith('temp_')) {
        continue;
      }
      final status =
          conversation.otherLastReadMessageId != null &&
              message.id.compareTo(conversation.otherLastReadMessageId!) <= 0
          ? MessageStatus.seen
          : conversation.otherLastDeliveredMessageId != null &&
                message.id.compareTo(
                      conversation.otherLastDeliveredMessageId!,
                    ) <=
                    0
          ? MessageStatus.delivered
          : MessageStatus.sent;
      _replaceMessage(message.id, _copy(message, status: status));
    }
  }

  ChatMessage _copy(
    ChatMessage value, {
    String? text,
    MessageStatus? status,
    bool? isDeleted,
  }) => ChatMessage(
    id: value.id,
    conversationId: value.conversationId,
    senderId: value.senderId,
    type: value.type,
    text: text ?? value.text,
    senderName: value.senderName,
    imageUrl: value.imageUrl,
    sentAt: value.sentAt,
    replyToMessageId: value.replyToMessageId,
    replyTo: value.replyTo,
    moment: value.moment,
    status: status ?? value.status,
    isDeleted: isDeleted ?? value.isDeleted,
    reactions: value.reactions,
  );
  String _newMessageId() =>
      'temp_${DateTime.now().microsecondsSinceEpoch}_${_localIdCounter++}';

  Future<void> onForeground() async {
    await _realtime?.connect();
    await refresh();
    await _realtime?.subscribeAll(_conversations.map((item) => item.id));
  }

  Future<void> onBackground() async {
    await _realtime?.disconnect();
  }

  @override
  void dispose() {
    _stopLocalTyping();
    for (final timer in _remoteTypingTimers.values) {
      timer.cancel();
    }
    _eventSubscription?.cancel();
    _stateSubscription?.cancel();
    if (selectedConversationId != null) {
      _realtime?.unsubscribe(selectedConversationId!);
    }
    unawaited(_realtime?.disconnect() ?? Future.value());
    super.dispose();
  }
}

String _safeChatError(String message, Object error) {
  debugPrint('[Chat] $message (${error.runtimeType})');
  return message;
}
