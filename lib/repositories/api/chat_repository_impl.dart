import '../../core/api/api_client.dart';
import '../../core/api/pagination_meta.dart';
import '../../core/repositories/chat_repository.dart';
import '../../core/repositories/repository_models.dart';
import '../../models/chat_message.dart';
import '../../models/chat_user.dart';
import '../../models/conversation.dart';

class ChatRepositoryImpl implements ChatRepository {
  ChatRepositoryImpl(this._client, {required this.currentUserId});
  final ApiClient _client;
  final String Function() currentUserId;

  @override
  Future<PaginatedResult<Conversation>> getConversations({
    String? cursor,
  }) async {
    final response = await _client.get<List<Conversation>>(
      '/conversations',
      query: {'cursor': ?cursor},
      decoder: (json) => (json as List)
          .whereType<Map>()
          .map(
            (item) => Conversation.fromJson(
              Map<String, dynamic>.from(item),
              currentUserId: currentUserId(),
            ),
          )
          .toList(),
    );
    return PaginatedResult(
      items: response.data,
      meta: response.meta ?? const PaginationMeta(hasMore: false),
    );
  }

  @override
  Future<Conversation> createConversation(String userId) async =>
      (await _client.post<Conversation>(
        '/conversations',
        data: {
          'type': 'direct',
          'member_ids': [userId],
        },
        decoder: (json) => Conversation.fromJson(
          Map<String, dynamic>.from(json as Map),
          currentUserId: currentUserId(),
        ),
      )).data;

  Conversation _decodeConversation(Object? json) => Conversation.fromJson(
    Map<String, dynamic>.from(json as Map),
    currentUserId: currentUserId(),
  );

  @override
  Future<Conversation> getConversation(String conversationId) async =>
      (await _client.get<Conversation>(
        '/conversations/$conversationId',
        decoder: _decodeConversation,
      )).data;

  @override
  Future<Conversation> createGroup(
    String name,
    List<String> memberIds, {
    String? description,
    String? mediaId,
  }) async => (await _client.post<Conversation>(
    '/conversations/groups',
    data: {
      'name': name,
      'member_ids': memberIds,
      'description': ?description,
      'media_id': ?mediaId,
    },
    decoder: _decodeConversation,
  )).data;

  @override
  Future<Conversation> updateGroup(
    String conversationId, {
    String? name,
    String? description,
    String? mediaId,
  }) async => (await _client.patch<Conversation>(
    '/conversations/$conversationId',
    data: {'name': ?name, 'description': ?description, 'media_id': ?mediaId},
    decoder: _decodeConversation,
  )).data;

  @override
  Future<Conversation> addGroupMembers(
    String conversationId,
    List<String> userIds,
  ) async => (await _client.post<Conversation>(
    '/conversations/$conversationId/members',
    data: {'user_ids': userIds},
    decoder: _decodeConversation,
  )).data;

  @override
  Future<void> removeGroupMember(String conversationId, String userId) =>
      _client.delete('/conversations/$conversationId/members/$userId');

  @override
  Future<void> leaveGroup(String conversationId) =>
      _client.postNoContent('/conversations/$conversationId/leave');

  @override
  Future<Conversation> transferGroupOwner(
    String conversationId,
    String userId,
  ) async => (await _client.post<Conversation>(
    '/conversations/$conversationId/transfer-owner',
    data: {'user_id': userId},
    decoder: _decodeConversation,
  )).data;

  @override
  Future<Conversation> setGroupAdmin(
    String conversationId,
    String userId, {
    required bool enabled,
  }) async {
    if (enabled) {
      return (await _client.post<Conversation>(
        '/conversations/$conversationId/admins/$userId',
        decoder: _decodeConversation,
      )).data;
    }
    await _client.delete('/conversations/$conversationId/admins/$userId');
    return getConversation(conversationId);
  }

  @override
  Future<List<ChatUser>> searchUsers({String query = ''}) async =>
      (await _client.get<List<ChatUser>>(
        '/users',
        query: {'q': query},
        decoder: (json) => (json as List)
            .whereType<Map>()
            .map((item) => ChatUser.fromJson(Map<String, dynamic>.from(item)))
            .toList(),
      )).data;
  @override
  Future<PaginatedResult<ChatMessage>> getMessages(
    String conversationId, {
    String? cursor,
  }) async {
    final response = await _client.get<List<ChatMessage>>(
      '/conversations/$conversationId/messages',
      query: {'cursor': ?cursor},
      decoder: (json) => (json as List)
          .whereType<Map>()
          .map((item) => ChatMessage.fromJson(Map<String, dynamic>.from(item)))
          .toList(),
    );
    return PaginatedResult(
      items: response.data,
      meta: response.meta ?? const PaginationMeta(hasMore: false),
    );
  }

  @override
  Future<ChatMessage> sendMessage(
    String conversationId,
    SendMessageInput input,
  ) async => (await _client.post<ChatMessage>(
    '/conversations/$conversationId/messages',
    data: {
      'type': input.type,
      if (input.content != null) 'content': input.content,
      if (input.mediaId != null) 'media_id': input.mediaId,
      if (input.replyToMessageId != null)
        'reply_to_message_id': input.replyToMessageId,
      if (input.sharedPostId != null) 'shared_post_id': input.sharedPostId,
    },
    decoder: (json) =>
        ChatMessage.fromJson(Map<String, dynamic>.from(json as Map)),
  )).data;
  @override
  Future<void> markAsRead(String conversationId, String lastMessageId) async {
    await _client.post<Object?>(
      '/conversations/$conversationId/read',
      data: {'last_read_message_id': lastMessageId},
      decoder: (json) => json,
    );
  }

  @override
  Future<void> markAsDelivered(
    String conversationId,
    String lastMessageId,
  ) async {
    await _client.post<Object?>(
      '/conversations/$conversationId/delivered',
      data: {'last_delivered_message_id': lastMessageId},
      decoder: (json) => json,
    );
  }

  @override
  Future<void> deleteMessage(String messageId) =>
      _client.delete('/messages/$messageId');
  @override
  Future<ChatMessage> addReaction(String messageId, String reaction) async =>
      (await _client.post<ChatMessage>(
        '/messages/$messageId/reactions',
        data: {'reaction': ChatMessage.reactionKey(reaction)},
        decoder: (json) =>
            ChatMessage.fromJson(Map<String, dynamic>.from(json as Map)),
      )).data;
  @override
  Future<void> removeReaction(String messageId, String reaction) =>
      _client.delete(
        '/messages/$messageId/reactions/${ChatMessage.reactionKey(reaction)}',
      );
}
