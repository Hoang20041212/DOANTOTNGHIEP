import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/chat_message.dart';
import '../../core/performance/performance_probe.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../network_media.dart';
import '../user_avatar.dart';

bool areChatMessagesInSameGroup(
  ChatMessage first,
  ChatMessage second, {
  Duration maximumGap = const Duration(minutes: 5),
}) {
  if (first.type == ChatMessageType.system ||
      second.type == ChatMessageType.system ||
      first.senderId != second.senderId ||
      first.sentAt.year != second.sentAt.year ||
      first.sentAt.month != second.sentAt.month ||
      first.sentAt.day != second.sentAt.day) {
    return false;
  }
  final gap = second.sentAt.difference(first.sentAt);
  return !gap.isNegative && gap <= maximumGap;
}

class ChatMessageBubble extends StatefulWidget {
  const ChatMessageBubble({
    super.key,
    required this.message,
    required this.isMine,
    required this.senderName,
    required this.replyMessage,
    required this.isLastMineMessage,
    required this.searchQuery,
    required this.onReply,
    required this.onReact,
    required this.onDelete,
    this.isFirstInGroup = true,
    this.isLastInGroup = true,
    this.showSenderName = true,
    this.senderAvatarUrl = '',
    this.onSenderProfile,
    this.seenByCount,
    this.onRetry,
    this.onOpenPost,
  });

  final ChatMessage message;
  final bool isMine;
  final String senderName;
  final ChatMessage? replyMessage;
  final bool isLastMineMessage;
  final bool isFirstInGroup;
  final bool isLastInGroup;
  final bool showSenderName;
  final String searchQuery;
  final VoidCallback onReply;
  final ValueChanged<String> onReact;
  final VoidCallback onDelete;
  final String senderAvatarUrl;
  final VoidCallback? onSenderProfile;
  final int? seenByCount;
  final VoidCallback? onRetry;
  final ValueChanged<String>? onOpenPost;

  @override
  State<ChatMessageBubble> createState() => _ChatMessageBubbleState();
}

class _ChatMessageBubbleState extends State<ChatMessageBubble> {
  bool _isHovered = false;

  String _timeLabel(DateTime time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.message.text ?? ''));
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Đã sao chép tin nhắn.')));
  }

  void _reply() {
    Navigator.of(context).pop();
    widget.onReply();
  }

  void _react(String emoji) {
    Navigator.of(context).pop();
    widget.onReact(emoji);
  }

  void _delete() {
    Navigator.of(context).pop();
    widget.onDelete();
  }

  Future<void> _showActions() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: AppSpacing.sm,
                children: ['❤️', '👍', '😂', '😮']
                    .map(
                      (emoji) => IconButton.filledTonal(
                        key: ValueKey(
                          'message-reaction-${widget.message.id}-$emoji',
                        ),
                        tooltip: 'Thả cảm xúc $emoji',
                        onPressed: () => _react(emoji),
                        icon: Text(emoji),
                      ),
                    )
                    .toList(),
              ),
              const Divider(),
              ListTile(
                key: ValueKey('message-action-reply-${widget.message.id}'),
                leading: const Icon(Icons.reply_rounded),
                title: const Text('Trả lời'),
                onTap: _reply,
              ),
              if (widget.message.type == ChatMessageType.text)
                ListTile(
                  key: ValueKey('message-action-copy-${widget.message.id}'),
                  leading: const Icon(Icons.copy_rounded),
                  title: const Text('Sao chép'),
                  onTap: _copy,
                ),
              if (widget.isMine)
                ListTile(
                  key: ValueKey('message-action-delete-${widget.message.id}'),
                  leading: Icon(
                    Icons.delete_outline_rounded,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  title: Text(
                    'Xóa tin nhắn',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  onTap: _delete,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _hoverActions(ColorScheme colors) {
    return Material(
      key: ValueKey('message-hover-actions-${widget.message.id}'),
      color: colors.surfaceContainerHigh,
      elevation: 3,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _hoverAction(Icons.reply_rounded, 'Trả lời', widget.onReply),
          _hoverAction(
            Icons.add_reaction_outlined,
            'Thả cảm xúc',
            () => widget.onReact('❤️'),
          ),
          _hoverAction(Icons.more_horiz_rounded, 'Thêm', _showActions),
        ],
      ),
    );
  }

  Widget _hoverAction(IconData icon, String tooltip, VoidCallback onPressed) {
    return IconButton(
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints.tightFor(width: 32, height: 32),
      padding: EdgeInsets.zero,
      onPressed: onPressed,
      icon: Icon(icon, size: 17),
    );
  }

  Widget _messageBody(ColorScheme colors, bool highlighted) {
    final message = widget.message;
    return Container(
      key: ValueKey('message-bubble-${message.id}'),
      padding: message.type == ChatMessageType.image
          ? const EdgeInsets.all(AppSpacing.xs)
          : const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
      decoration: BoxDecoration(
        color: widget.isMine
            ? colors.primaryContainer.withValues(alpha: .72)
            : colors.surfaceContainerHighest,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(
            !widget.isMine && !widget.isFirstInGroup
                ? AppRadius.small
                : AppRadius.large,
          ),
          topRight: Radius.circular(
            widget.isMine && !widget.isFirstInGroup
                ? AppRadius.small
                : AppRadius.large,
          ),
          bottomLeft: Radius.circular(
            !widget.isMine && !widget.isLastInGroup
                ? AppRadius.small
                : AppRadius.large,
          ),
          bottomRight: Radius.circular(
            widget.isMine && !widget.isLastInGroup
                ? AppRadius.small
                : AppRadius.large,
          ),
        ),
        border: Border.all(
          color: highlighted
              ? colors.primary
              : colors.outlineVariant.withValues(alpha: .45),
          width: highlighted ? 1.5 : 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (message.moment case final moment?) ...[
            Container(
              key: ValueKey('moment-reply-preview-${message.id}'),
              width: 280,
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: colors.surface.withValues(alpha: .55),
                borderRadius: BorderRadius.circular(AppRadius.medium),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    moment.isExpired
                        ? 'Khoảnh khắc đã hết hạn'
                        : 'Đã trả lời khoảnh khắc của bạn',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (!moment.isExpired && moment.mediaUrl != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.small),
                      child: SizedBox(
                        height: 100,
                        width: double.infinity,
                        child: NetworkMedia(url: moment.mediaUrl!),
                      ),
                    ),
                  ],
                  if (!moment.isExpired &&
                      (moment.caption?.isNotEmpty ?? false))
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xs),
                      child: Text(
                        moment.caption!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (widget.replyMessage case final reply?) ...[
            Container(
              key: ValueKey('reply-preview-${message.id}'),
              padding: const EdgeInsets.all(AppSpacing.sm),
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              decoration: BoxDecoration(
                color: colors.surface.withValues(alpha: .5),
                border: Border(
                  left: BorderSide(color: colors.primary, width: 2),
                ),
                borderRadius: BorderRadius.circular(AppRadius.medium),
              ),
              child: Text(
                reply.text ?? 'Ảnh',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
          if (message.type == ChatMessageType.post) ...[
            _SharedPostPreview(
              reference: message.sharedPost,
              onOpen: widget.onOpenPost,
            ),
          ] else if (message.type == ChatMessageType.image) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.medium),
              child: SizedBox(
                width: 280,
                child: AspectRatio(
                  aspectRatio: 4 / 3,
                  child: NetworkMedia(url: message.imageUrl ?? ''),
                ),
              ),
            ),
            if (message.text != null)
              Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Text(message.text!),
              ),
          ] else
            Text(message.text ?? ''),
        ],
      ),
    );
  }

  Widget _metadata(ColorScheme colors) {
    final message = widget.message;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _timeLabel(message.sentAt),
          style: Theme.of(
            context,
          ).textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
        ),
        if (widget.isLastMineMessage) ...[
          const SizedBox(width: AppSpacing.xs),
          Text(
            widget.seenByCount != null && widget.seenByCount! > 0
                ? 'Đã xem bởi ${widget.seenByCount} người'
                : switch (message.status) {
                    MessageStatus.seen => 'Đã xem',
                    MessageStatus.delivered => 'Đã nhận',
                    MessageStatus.sent => 'Đã gửi',
                    MessageStatus.sending => 'Đang gửi',
                    MessageStatus.failed => 'Gửi thất bại',
                  },
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: colors.primary),
          ),
          if (message.status == MessageStatus.failed && widget.onRetry != null)
            IconButton(
              key: ValueKey('message-retry-${message.id}'),
              tooltip: 'Thử gửi lại',
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints.tightFor(width: 24, height: 24),
              padding: EdgeInsets.zero,
              onPressed: widget.onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 15),
            ),
        ],
      ],
    );
  }

  Widget _reactions(ColorScheme colors) {
    return Transform.translate(
      offset: const Offset(0, -1),
      child: Wrap(
        spacing: AppSpacing.xs,
        children: widget.message.reactions
            .map(
              (emoji) => InkWell(
                key: ValueKey('reaction-chip-${widget.message.id}-$emoji'),
                onTap: () => widget.onReact(emoji),
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(
                      color: colors.outlineVariant.withValues(alpha: .55),
                    ),
                  ),
                  child: Text(emoji, style: const TextStyle(fontSize: 12)),
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    PerformanceProbe.markBuild('ChatMessageBubble:${widget.message.id}');
    final message = widget.message;
    if (message.type == ChatMessageType.system) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Center(
          child: Text(
            message.text ?? '',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    final colors = Theme.of(context).colorScheme;
    final highlighted =
        widget.searchQuery.isNotEmpty &&
        (message.text ?? '').toLowerCase().contains(
          widget.searchQuery.toLowerCase(),
        );

    return MouseRegion(
      cursor: SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        key: ValueKey('message-${message.id}'),
        behavior: HitTestBehavior.translucent,
        onLongPress: _showActions,
        child: Padding(
          padding: EdgeInsets.only(
            top: widget.isFirstInGroup ? 10 : 2,
            bottom: widget.isLastInGroup ? 1 : 0,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 700;
              final avatarSize = compact ? 28.0 : 32.0;
              final maxBubbleWidth =
                  constraints.maxWidth * (compact ? .78 : .65);
              final showAvatar = !widget.isMine && widget.isFirstInGroup;
              final showName = showAvatar && widget.showSenderName;
              final showMetadata =
                  widget.isLastInGroup ||
                  widget.isLastMineMessage ||
                  message.status == MessageStatus.failed;

              final content = ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxBubbleWidth),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: widget.isMine
                      ? CrossAxisAlignment.end
                      : CrossAxisAlignment.start,
                  children: [
                    if (showName) ...[
                      InkWell(
                        key: ValueKey('message-sender-name-${message.id}'),
                        onTap: widget.onSenderProfile,
                        child: Text(
                          widget.senderName,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: colors.primary.withValues(alpha: .86),
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                      const SizedBox(height: 3),
                    ],
                    _messageBody(colors, highlighted),
                    if (showMetadata) ...[
                      const SizedBox(height: 2),
                      _metadata(colors),
                    ],
                    if (message.reactions.isNotEmpty) _reactions(colors),
                  ],
                ),
              );

              return Align(
                alignment: widget.isMine
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                heightFactor: 1,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (widget.isMine && _isHovered && !compact) ...[
                      _hoverActions(colors),
                      const SizedBox(width: 6),
                    ],
                    if (!widget.isMine) ...[
                      if (showAvatar)
                        InkWell(
                          key: ValueKey('message-sender-${message.senderId}'),
                          mouseCursor: SystemMouseCursors.click,
                          onTap: widget.onSenderProfile,
                          borderRadius: BorderRadius.circular(avatarSize / 2),
                          child: UserAvatar(
                            imageUrl: widget.senderAvatarUrl,
                            size: avatarSize,
                          ),
                        )
                      else
                        SizedBox(width: avatarSize),
                      const SizedBox(width: AppSpacing.sm),
                    ],
                    Flexible(fit: FlexFit.loose, child: content),
                    if (!widget.isMine && _isHovered && !compact) ...[
                      const SizedBox(width: 6),
                      _hoverActions(colors),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SharedPostPreview extends StatelessWidget {
  const _SharedPostPreview({required this.reference, required this.onOpen});
  final ChatPostReference? reference;
  final ValueChanged<String>? onOpen;

  @override
  Widget build(BuildContext context) {
    final item = reference;
    if (item == null || !item.available || item.id == null) {
      return const SizedBox(
        width: 260,
        child: Text('Nội dung không còn khả dụng.'),
      );
    }
    return InkWell(
      key: ValueKey('chat-shared-post-${item.id}'),
      onTap: () => onOpen?.call(item.id!),
      child: SizedBox(
        width: 280,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.authorName ?? 'Bài viết',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            if (item.caption?.isNotEmpty == true)
              Text(item.caption!, maxLines: 3, overflow: TextOverflow.ellipsis),
            if (item.thumbnailUrl?.isNotEmpty == true)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.medium),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: NetworkMedia(url: item.thumbnailUrl!),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
