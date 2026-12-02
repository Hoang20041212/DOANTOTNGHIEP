import '../../models/chat_message.dart';
import '../../models/conversation.dart';
import '../../models/chat_user.dart';
import 'repository_models.dart';

abstract interface class ChatRepository {
  Future<PaginatedResult<Conversation>> getConversations({String? cursor});
  Future<Conversation> createConversation(String userId);
  Future<Conversation> getConversation(String conversationId);
  Future<Conversation> createGroup(
    String name,
    List<String> memberIds, {
    String? description,
    String? mediaId,
  });
  Future<Conversation> updateGroup(
    String conversationId, {
    String? name,
    String? description,
    String? mediaId,
  });
  Future<Conversation> addGroupMembers(
    String conversationId,
    List<String> userIds,
  );
  Future<void> removeGroupMember(String conversationId, String userId);
  Future<void> leaveGroup(String conversationId);
  Future<Conversation> transferGroupOwner(String conversationId, String userId);
  Future<Conversation> setGroupAdmin(
    String conversationId,
    String userId, {
    required bool enabled,
  });
  Future<List<ChatUser>> searchUsers({String query = ''});
  Future<PaginatedResult<ChatMessage>> getMessages(
    String conversationId, {
    String? cursor,
  });
  Future<ChatMessage> sendMessage(
    String conversationId,
    SendMessageInput input,
  );
  Future<void> markAsRead(String conversationId, String lastMessageId);
  Future<void> markAsDelivered(String conversationId, String lastMessageId);
  Future<void> deleteMessage(String messageId);
  Future<ChatMessage> addReaction(String messageId, String reaction);
  Future<void> removeReaction(String messageId, String reaction);
}
