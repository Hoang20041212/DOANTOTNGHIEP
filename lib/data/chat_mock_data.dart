import '../models/chat_message.dart';
import '../models/chat_user.dart';
import '../models/conversation.dart';

abstract final class ChatMockData {
  static const currentUserId = 'user_current';

  static const _conversationPreviews = <String>[
    'Tấm ảnh này đẹp quá ✨',
    'Mai gặp nhé',
    'Mình gửi brief rồi nha',
    'Cảm ơn bạn nhiều!',
    'Cuối tuần đi cà phê không?',
    'Bản build mới ổn hơn rồi',
    'Để mình xem lại nhé',
    'Đà Lạt mùa này đẹp lắm',
  ];

  static const users = <ChatUser>[
    ChatUser(
      id: currentUserId,
      displayName: 'Minh Anh',
      username: '@minhanh.lume',
      avatarUrl: 'https://i.pravatar.cc/180?img=12',
      isOnline: true,
      lastActive: 'Đang hoạt động',
    ),
    ChatUser(
      id: 'user_01',
      displayName: 'An Nhiên',
      username: '@annhien.frames',
      avatarUrl: 'https://i.pravatar.cc/180?img=45',
      isOnline: true,
      lastActive: 'Đang hoạt động',
    ),
    ChatUser(
      id: 'user_02',
      displayName: 'Gia Huy',
      username: '@huyframes',
      avatarUrl: 'https://i.pravatar.cc/180?img=11',
      isOnline: true,
      lastActive: 'Đang hoạt động',
    ),
    ChatUser(
      id: 'user_03',
      displayName: 'Hà My',
      username: '@hamy.creates',
      avatarUrl: 'https://i.pravatar.cc/180?img=32',
      isOnline: false,
      lastActive: 'Hoạt động 12 phút trước',
    ),
    ChatUser(
      id: 'user_04',
      displayName: 'Bảo Long',
      username: '@baolong.jpg',
      avatarUrl: 'https://i.pravatar.cc/180?img=15',
      isOnline: false,
      lastActive: 'Hoạt động 1 giờ trước',
    ),
    ChatUser(
      id: 'user_05',
      displayName: 'Ngọc Linh',
      username: '@linh.notes',
      avatarUrl: 'https://i.pravatar.cc/180?img=44',
      isOnline: true,
      lastActive: 'Đang hoạt động',
    ),
    ChatUser(
      id: 'user_06',
      displayName: 'Khôi Trần',
      username: '@khoi.builds',
      avatarUrl: 'https://i.pravatar.cc/180?img=13',
      isOnline: false,
      lastActive: 'Hoạt động hôm qua',
    ),
    ChatUser(
      id: 'user_07',
      displayName: 'Uyên Chi',
      username: '@uyenchi.notes',
      avatarUrl: 'https://i.pravatar.cc/180?img=49',
      isOnline: true,
      lastActive: 'Đang hoạt động',
    ),
    ChatUser(
      id: 'user_08',
      displayName: 'Lâm Đi Đây',
      username: '@lam.didau',
      avatarUrl: 'https://i.pravatar.cc/180?img=52',
      isOnline: false,
      lastActive: 'Hoạt động 35 phút trước',
    ),
    ChatUser(
      id: 'user_09',
      displayName: 'Mai Phương',
      username: '@maiphuong.design',
      avatarUrl: 'https://i.pravatar.cc/180?img=48',
      isOnline: true,
      lastActive: 'Đang hoạt động',
    ),
  ];

  static const sharedMediaUrls = <String>[
    'https://images.unsplash.com/photo-1500530855697-b586d89ba3ee?auto=format&fit=crop&w=400&q=80',
    'https://images.unsplash.com/photo-1497215728101-856f4ea42174?auto=format&fit=crop&w=400&q=80',
    'https://images.unsplash.com/photo-1518005020951-eccb494ad742?auto=format&fit=crop&w=400&q=80',
    'https://images.unsplash.com/photo-1452780212940-6f5c0d14d848?auto=format&fit=crop&w=400&q=80',
    'https://images.unsplash.com/photo-1507525428034-b723cf961d3e?auto=format&fit=crop&w=400&q=80',
    'https://images.unsplash.com/photo-1473448912268-2022ce9509d8?auto=format&fit=crop&w=400&q=80',
  ];

  static List<Conversation> createConversations() {
    final now = DateTime.now();
    return List.generate(8, (index) {
      return Conversation(
        id: 'conversation_0${index + 1}',
        participantId: 'user_0${index + 1}',
        lastMessageText: _conversationPreviews[index],
        lastMessageAt: now.subtract(Duration(minutes: 2 + index * 17)),
        unreadCount: index == 0 ? 3 : (index == 2 ? 1 : 0),
        isTyping: index == 1,
      );
    });
  }

  static List<ChatMessage> createMessages() {
    final now = DateTime.now();
    final messages = <ChatMessage>[];
    for (
      var conversationIndex = 1;
      conversationIndex <= 8;
      conversationIndex++
    ) {
      final conversationId = 'conversation_0$conversationIndex';
      final otherUserId = 'user_0$conversationIndex';
      final base = now.subtract(Duration(hours: conversationIndex));
      messages.addAll([
        ChatMessage(
          id: '${conversationId}_msg_01',
          conversationId: conversationId,
          senderId: 'system',
          type: ChatMessageType.system,
          text: 'Hai bạn đã bắt đầu theo dõi nhau.',
          sentAt: base.subtract(const Duration(days: 1, minutes: 20)),
        ),
        ChatMessage(
          id: '${conversationId}_msg_02',
          conversationId: conversationId,
          senderId: otherUserId,
          type: ChatMessageType.text,
          text: 'Chào bạn, hôm nay bạn thế nào?',
          sentAt: base.subtract(const Duration(days: 1, minutes: 12)),
        ),
        ChatMessage(
          id: '${conversationId}_msg_03',
          conversationId: conversationId,
          senderId: currentUserId,
          type: ChatMessageType.text,
          text: 'Mình ổn, đang hoàn thiện một ý tưởng mới.',
          sentAt: base.subtract(const Duration(days: 1, minutes: 8)),
          status: MessageStatus.seen,
        ),
        ChatMessage(
          id: '${conversationId}_msg_04',
          conversationId: conversationId,
          senderId: otherUserId,
          type: ChatMessageType.image,
          imageUrl:
              sharedMediaUrls[(conversationIndex - 1) % sharedMediaUrls.length],
          text: 'Mình vừa chụp được khoảnh khắc này.',
          sentAt: base.subtract(const Duration(minutes: 35)),
          reactions: {'❤️'},
        ),
        ChatMessage(
          id: '${conversationId}_msg_05',
          conversationId: conversationId,
          senderId: currentUserId,
          type: ChatMessageType.text,
          text: 'Tấm ảnh có ánh sáng rất đẹp!',
          sentAt: base.subtract(const Duration(minutes: 30)),
          replyToMessageId: '${conversationId}_msg_04',
          status: MessageStatus.seen,
          reactions: {'👍'},
        ),
        ChatMessage(
          id: '${conversationId}_msg_06',
          conversationId: conversationId,
          senderId: otherUserId,
          type: ChatMessageType.text,
          text: 'Cảm ơn bạn, mình cũng thích màu của buổi chiều đó.',
          sentAt: base.subtract(const Duration(minutes: 24)),
        ),
        ChatMessage(
          id: '${conversationId}_msg_07',
          conversationId: conversationId,
          senderId: currentUserId,
          type: ChatMessageType.text,
          text: 'Hôm nào cùng đi chụp nhé.',
          sentAt: base.subtract(const Duration(minutes: 18)),
          status: MessageStatus.delivered,
        ),
        ChatMessage(
          id: '${conversationId}_msg_08',
          conversationId: conversationId,
          senderId: otherUserId,
          type: ChatMessageType.text,
          text: _conversationPreviews[conversationIndex - 1],
          sentAt: base.subtract(const Duration(minutes: 10)),
        ),
      ]);
    }
    return messages;
  }
}
