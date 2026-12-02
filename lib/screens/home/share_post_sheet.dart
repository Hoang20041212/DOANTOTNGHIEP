import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/repositories/chat_repository.dart';
import '../../core/repositories/repository_models.dart';
import '../../data/feed_controller.dart';
import '../../models/conversation.dart';
import '../../models/post.dart';
import '../../services/native_share_service.dart';

abstract final class SharePostSheet {
  static String canonicalUrl(String postId) {
    final origin = kIsWeb && Uri.base.hasAuthority
        ? '${Uri.base.scheme}://${Uri.base.authority}'
        : 'https://lume.app';
    return '$origin/post/${Uri.encodeComponent(postId)}';
  }

  static Future<void> show(
    BuildContext context, {
    required Post post,
    FeedController? feedController,
    ChatRepository? chatRepository,
  }) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            key: const ValueKey('share-copy-link'),
            leading: const Icon(Icons.link_rounded),
            title: const Text('Sao chép liên kết'),
            onTap: () async {
              await Clipboard.setData(
                ClipboardData(text: canonicalUrl(post.id)),
              );
              if (sheetContext.mounted) {
                Navigator.pop(sheetContext);
              }
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Đã sao chép liên kết.')),
                );
              }
            },
          ),
          ListTile(
            key: const ValueKey('share-external'),
            leading: const Icon(Icons.ios_share_rounded),
            title: const Text('Chia sẻ bên ngoài'),
            onTap: () async {
              Navigator.pop(sheetContext);
              await NativeShareService.share(
                text: canonicalUrl(post.id),
                title: 'Bài viết trên Lume',
              );
            },
          ),
          if (chatRepository != null)
            ListTile(
              key: const ValueKey('share-to-chat'),
              leading: const Icon(Icons.chat_bubble_outline_rounded),
              title: const Text('Gửi vào tin nhắn'),
              onTap: () {
                Navigator.pop(sheetContext);
                _shareToChat(context, post, chatRepository);
              },
            ),
          if (feedController != null) ...[
            ListTile(
              key: const ValueKey('share-repost'),
              leading: const Icon(Icons.repeat_rounded),
              title: Text(post.isReposted ? 'Hoàn tác đăng lại' : 'Đăng lại'),
              onTap: () {
                Navigator.pop(sheetContext);
                feedController.toggleRepost(post.id);
              },
            ),
            ListTile(
              key: const ValueKey('share-quote'),
              leading: const Icon(Icons.format_quote_rounded),
              title: const Text('Trích dẫn bài viết'),
              onTap: () {
                Navigator.pop(sheetContext);
                _quote(context, post, feedController);
              },
            ),
          ],
        ],
      ),
    ),
  );

  static Future<void> _quote(
    BuildContext context,
    Post post,
    FeedController controller,
  ) async {
    final text = TextEditingController();
    final content = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey('quote-composer'),
        title: const Text('Trích dẫn bài viết'),
        content: TextField(
          key: const ValueKey('quote-content'),
          controller: text,
          autofocus: true,
          minLines: 3,
          maxLines: 8,
          maxLength: 5000,
          decoration: const InputDecoration(
            hintText: 'Thêm suy nghĩ của bạn...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Hủy'),
          ),
          FilledButton(
            key: const ValueKey('quote-submit'),
            onPressed: () {
              if (text.text.trim().isNotEmpty) {
                Navigator.pop(dialogContext, text.text.trim());
              }
            },
            child: const Text('Đăng'),
          ),
        ],
      ),
    );
    text.dispose();
    if (content != null) {
      await controller.quotePost(post.id, content);
    }
  }

  static Future<void> _shareToChat(
    BuildContext context,
    Post post,
    ChatRepository repository,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => FutureBuilder(
        future: repository.getConversations(),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const SizedBox(
              height: 220,
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasError) {
            return const SizedBox(
              height: 220,
              child: Center(child: Text('Không thể tải cuộc trò chuyện.')),
            );
          }
          final conversations = snapshot.data?.items ?? const <Conversation>[];
          if (conversations.isEmpty) {
            return const SizedBox(
              height: 220,
              child: Center(child: Text('Chưa có cuộc trò chuyện.')),
            );
          }
          return SafeArea(
            child: ListView(
              shrinkWrap: true,
              children: [
                const ListTile(title: Text('Gửi bài viết vào')),
                ...conversations.map(
                  (conversation) => ListTile(
                    key: ValueKey('share-conversation-${conversation.id}'),
                    leading: const CircleAvatar(
                      child: Icon(Icons.chat_rounded),
                    ),
                    title: Text(
                      conversation.displayName.isEmpty
                          ? conversation.lastMessageText
                          : conversation.displayName,
                    ),
                    onTap: () async {
                      await repository.sendMessage(
                        conversation.id,
                        SendMessageInput(type: 'post', sharedPostId: post.id),
                      );
                      if (sheetContext.mounted) {
                        Navigator.pop(sheetContext);
                      }
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Đã gửi bài viết.')),
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
