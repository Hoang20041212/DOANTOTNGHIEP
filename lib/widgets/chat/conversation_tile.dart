import 'package:flutter/material.dart';

import '../../models/chat_user.dart';
import '../../models/conversation.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../user_avatar.dart';

class ConversationTile extends StatelessWidget {
  const ConversationTile({
    super.key,
    required this.conversation,
    required this.user,
    required this.isSelected,
    required this.onTap,
    this.onAvatarTap,
  });

  final Conversation conversation;
  final ChatUser user;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback? onAvatarTap;

  String _timeLabel(DateTime time) {
    final difference = DateTime.now().difference(time);
    if (difference.inMinutes < 1) return 'Vừa xong';
    if (difference.inMinutes < 60) return '${difference.inMinutes} phút';
    if (difference.inHours < 24) return '${difference.inHours} giờ';
    return '${time.day}/${time.month}';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final unread = conversation.unreadCount > 0;
    final title = conversation.isGroup
        ? conversation.displayName
        : user.displayName;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      child: InkWell(
        key: ValueKey('conversation-${conversation.id}'),
        mouseCursor: SystemMouseCursors.click,
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.large),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: isSelected
                ? colorScheme.primaryContainer.withValues(alpha: .42)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.large),
          ),
          child: Row(
            children: [
              InkWell(
                key: ValueKey('conversation-avatar-${user.id}'),
                mouseCursor: SystemMouseCursors.click,
                onTap: onAvatarTap,
                borderRadius: BorderRadius.circular(26),
                child: conversation.isGroup
                    ? CircleAvatar(
                        radius: 24,
                        backgroundImage:
                            conversation.avatarUrl?.isNotEmpty == true
                            ? NetworkImage(conversation.avatarUrl!)
                            : null,
                        child: conversation.avatarUrl?.isNotEmpty == true
                            ? null
                            : const Icon(Icons.groups_rounded),
                      )
                    : UserAvatar(
                        imageUrl: user.avatarUrl,
                        size: 48,
                        showOnline: user.isOnline,
                      ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: unread
                                  ? FontWeight.w900
                                  : FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          _timeLabel(conversation.lastMessageAt),
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            conversation.isTyping
                                ? '${conversation.typingLabel ?? user.displayName} đang nhập...'
                                : conversation.lastMessageText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: conversation.isTyping
                                      ? colorScheme.primary
                                      : colorScheme.onSurfaceVariant,
                                  fontWeight: unread
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                                  fontStyle: conversation.isTyping
                                      ? FontStyle.italic
                                      : null,
                                ),
                          ),
                        ),
                        if (unread) ...[
                          const SizedBox(width: AppSpacing.sm),
                          Container(
                            key: ValueKey(
                              'conversation-unread-${conversation.id}',
                            ),
                            constraints: const BoxConstraints(
                              minWidth: 20,
                              minHeight: 20,
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: colorScheme.primary,
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                            ),
                            child: Text(
                              '${conversation.unreadCount}',
                              style: TextStyle(
                                color: colorScheme.onPrimary,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
