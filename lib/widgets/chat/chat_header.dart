import 'package:flutter/material.dart';

import '../../models/chat_user.dart';
import '../../theme/app_spacing.dart';
import '../user_avatar.dart';

class ChatHeader extends StatelessWidget {
  const ChatHeader({
    super.key,
    required this.user,
    required this.showBackButton,
    required this.onSearch,
    required this.onInfo,
    required this.onProfile,
    this.onBack,
    this.groupName,
    this.groupAvatarUrl,
    this.groupMemberCount,
  });

  final ChatUser user;
  final bool showBackButton;
  final VoidCallback onSearch;
  final VoidCallback onInfo;
  final VoidCallback onProfile;
  final VoidCallback? onBack;
  final String? groupName;
  final String? groupAvatarUrl;
  final int? groupMemberCount;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: colorScheme.surface,
      child: Container(
        height: 72,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: colorScheme.outlineVariant.withValues(alpha: .65),
            ),
          ),
        ),
        child: Row(
          children: [
            if (showBackButton)
              IconButton(
                tooltip: 'Quay lại',
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back_rounded),
              ),
            InkWell(
              key: ValueKey('chat-header-profile-${user.id}'),
              mouseCursor: SystemMouseCursors.click,
              onTap: onProfile,
              borderRadius: BorderRadius.circular(24),
              child: groupName != null
                  ? CircleAvatar(
                      radius: 21,
                      backgroundImage: groupAvatarUrl?.isNotEmpty == true
                          ? NetworkImage(groupAvatarUrl!)
                          : null,
                      child: groupAvatarUrl?.isNotEmpty == true
                          ? null
                          : const Icon(Icons.groups_rounded),
                    )
                  : UserAvatar(
                      imageUrl: user.avatarUrl,
                      size: 42,
                      showOnline: user.isOnline,
                    ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: InkWell(
                mouseCursor: SystemMouseCursors.click,
                onTap: onProfile,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      groupName ?? user.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      user.isOnline ? 'Đang hoạt động' : user.lastActive,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: user.isOnline
                            ? colorScheme.primary
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            IconButton(
              key: const ValueKey('chat-search-button'),
              tooltip: 'Tìm trong cuộc trò chuyện',
              onPressed: onSearch,
              icon: const Icon(Icons.search_rounded),
            ),
            IconButton(
              tooltip: 'Thông tin cuộc trò chuyện',
              onPressed: onInfo,
              icon: const Icon(Icons.info_outline_rounded),
            ),
          ],
        ),
      ),
    );
  }
}
