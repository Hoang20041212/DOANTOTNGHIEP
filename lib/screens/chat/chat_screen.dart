import 'package:flutter/material.dart';

import '../../data/chat_controller.dart';
import '../../core/performance/performance_probe.dart';
import '../../models/chat_message.dart';
import '../../models/chat_user.dart';
import '../../models/conversation.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/chat/chat_header.dart';
import '../../widgets/chat/chat_info_panel.dart';
import '../../widgets/chat/chat_input_bar.dart';
import '../../widgets/chat/chat_message_bubble.dart';
import '../../widgets/chat/group_info_panel.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.controller,
    required this.conversationId,
    this.embedded = false,
    this.infoPanelVisible = false,
    this.onOpenProfile,
    this.onOpenPost,
  });

  final ChatController controller;
  final String conversationId;
  final bool embedded;
  final bool infoPanelVisible;
  final ValueChanged<String>? onOpenProfile;
  final ValueChanged<String>? onOpenPost;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _messageSearchController =
      TextEditingController();
  bool _searchVisible = false;
  String _messageQuery = '';
  int _lastMessageCount = 0;
  String? _lastLatestMessageId;
  int? _lastUiSignature;

  ChatController get controller => widget.controller;

  Conversation get conversation => controller.conversations.firstWhere(
    (item) => item.id == widget.conversationId,
  );

  ChatUser get user => controller.userById(conversation.participantId);

  @override
  void initState() {
    super.initState();
    controller.addListener(_handleControllerChanged);
    _scrollController.addListener(_handleScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (controller.selectedConversationId != widget.conversationId) {
        controller.selectConversation(widget.conversationId);
      }
      _scrollToBottom(jump: true);
    });
  }

  void _handleScroll() {
    if (_scrollController.hasClients && _scrollController.offset < 120) {
      controller.loadOlderMessages();
    }
  }

  @override
  void didUpdateWidget(ChatScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleControllerChanged);
      controller.addListener(_handleControllerChanged);
    }
    if (oldWidget.conversationId != widget.conversationId) {
      _messageQuery = '';
      _messageSearchController.clear();
      _lastMessageCount = 0;
      _lastLatestMessageId = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToBottom(jump: true);
      });
    }
  }

  void _handleControllerChanged() {
    if (!mounted) return;
    final nextSignature = _uiSignature();
    if (_lastUiSignature == nextSignature) return;
    _lastUiSignature = nextSignature;
    final messages = controller.messagesFor(widget.conversationId);
    final count = messages.length;
    final wasNearBottom =
        !_scrollController.hasClients ||
        _scrollController.position.maxScrollExtent -
                _scrollController.position.pixels <
            120;
    final latestIsMine =
        messages.lastOrNull?.senderId == controller.currentUserId;
    final receivedNewLatest =
        count > _lastMessageCount &&
        messages.lastOrNull?.id != _lastLatestMessageId;
    final shouldScroll = receivedNewLatest && (wasNearBottom || latestIsMine);
    setState(() {});
    if (shouldScroll) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
    }
  }

  int _uiSignature() {
    final target = controller.conversations
        .where((item) => item.id == widget.conversationId)
        .firstOrNull;
    final messages = controller.messagesFor(widget.conversationId);
    return Object.hashAll([
      target?.lastMessageText,
      target?.isTyping,
      target?.typingLabel,
      target?.otherLastReadMessageId,
      target?.otherLastDeliveredMessageId,
      target == null
          ? null
          : controller.userById(target.participantId).isOnline,
      controller.isLoadingMessages,
      controller.errorMessage,
      controller.replyingTo?.id,
      for (final message in messages) ...[
        message.id,
        message.text,
        message.status,
        message.isDeleted,
        ...(message.reactions.toList()..sort()),
      ],
    ]);
  }

  void _scrollToBottom({bool jump = false}) {
    if (!_scrollController.hasClients) return;
    final target = _scrollController.position.maxScrollExtent;
    if (jump) {
      _scrollController.jumpTo(target);
    } else {
      _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _toggleSearch() {
    setState(() {
      _searchVisible = !_searchVisible;
      if (!_searchVisible) {
        _messageQuery = '';
        _messageSearchController.clear();
      }
    });
  }

  Future<void> _showInfo() async {
    if (widget.infoPanelVisible) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => FractionallySizedBox(
        heightFactor: .82,
        child: conversation.isGroup
            ? GroupInfoPanel(
                controller: controller,
                conversation: conversation,
                onLeft: () => Navigator.of(context).pop(),
              )
            : ChatInfoPanel(
                user: user,
                onProfile: () => widget.onOpenProfile?.call(user.id),
                onSearch: () {
                  Navigator.of(context).pop();
                  _toggleSearch();
                },
                sharedMediaUrls: controller
                    .messagesFor(widget.conversationId)
                    .where((message) => message.imageUrl != null)
                    .map((message) => message.imageUrl!)
                    .toList(),
              ),
      ),
    );
  }

  String _dateLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    final difference = today.difference(day).inDays;
    if (difference == 0) return 'Hôm nay';
    if (difference == 1) return 'Hôm qua';
    return '${date.day} tháng ${date.month}';
  }

  bool _differentDay(DateTime first, DateTime second) =>
      first.year != second.year ||
      first.month != second.month ||
      first.day != second.day;

  @override
  void dispose() {
    controller.removeListener(_handleControllerChanged);
    _scrollController.dispose();
    _messageSearchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    PerformanceProbe.markBuild('ChatScreen');
    final allMessages = controller.messagesFor(widget.conversationId);
    _lastUiSignature = _uiSignature();
    _lastMessageCount = allMessages.length;
    _lastLatestMessageId = allMessages.lastOrNull?.id;
    final messages = _messageQuery.isEmpty
        ? allMessages
        : controller.searchMessages(widget.conversationId, _messageQuery);
    final lastMineId = allMessages
        .where((message) => message.senderId == controller.currentUserId)
        .lastOrNull
        ?.id;

    final content = Column(
      children: [
        ChatHeader(
          user: user,
          groupName: conversation.isGroup ? conversation.displayName : null,
          groupAvatarUrl: conversation.avatarUrl,
          groupMemberCount: conversation.memberCount,
          showBackButton: !widget.embedded,
          onBack: () => Navigator.of(context).pop(),
          onSearch: _toggleSearch,
          onInfo: _showInfo,
          onProfile: conversation.isGroup
              ? _showInfo
              : () => widget.onOpenProfile?.call(user.id),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          child: _searchVisible
              ? _MessageSearchBar(
                  controller: _messageSearchController,
                  resultCount: messages.length,
                  onChanged: (value) => setState(() => _messageQuery = value),
                  onClose: _toggleSearch,
                )
              : const SizedBox.shrink(),
        ),
        Expanded(
          child: messages.isEmpty
              ? const _NoMessagesFound()
              : Scrollbar(
                  controller: _scrollController,
                  thickness: 4,
                  radius: const Radius.circular(AppRadius.pill),
                  child: ListView.builder(
                    key: const ValueKey('chat-message-list'),
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.lg,
                    ),
                    itemCount:
                        messages.length + (conversation.isTyping ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == messages.length) {
                        return _TypingIndicator(
                          userName:
                              conversation.typingLabel ?? user.displayName,
                        );
                      }
                      final message = messages[index];
                      final showDate =
                          index == 0 ||
                          _differentDay(
                            messages[index - 1].sentAt,
                            message.sentAt,
                          );
                      final isMine =
                          message.senderId == controller.currentUserId;
                      final isFirstInGroup =
                          index == 0 ||
                          showDate ||
                          !areChatMessagesInSameGroup(
                            messages[index - 1],
                            message,
                          );
                      final isLastInGroup =
                          index == messages.length - 1 ||
                          !areChatMessagesInSameGroup(
                            message,
                            messages[index + 1],
                          );
                      final sender = controller.userById(message.senderId);
                      final reply =
                          controller.messageById(message.replyToMessageId) ??
                          message.replyTo;
                      return Column(
                        children: [
                          if (showDate)
                            _DateSeparator(label: _dateLabel(message.sentAt)),
                          ChatMessageBubble(
                            message: message,
                            isMine: isMine,
                            senderName: isMine ? 'Bạn' : sender.displayName,
                            replyMessage: reply,
                            isLastMineMessage: message.id == lastMineId,
                            isFirstInGroup: isFirstInGroup,
                            isLastInGroup: isLastInGroup,
                            showSenderName: conversation.isGroup,
                            searchQuery: _messageQuery,
                            onReply: () => controller.setReply(message),
                            onReact: (emoji) =>
                                controller.toggleReaction(message.id, emoji),
                            onDelete: () =>
                                controller.deleteMessage(message.id),
                            senderAvatarUrl: sender.avatarUrl,
                            seenByCount: conversation.isGroup && isMine
                                ? conversation.members.where((member) {
                                    final cursor = member.lastReadMessageId;
                                    return member.id !=
                                            controller.currentUserId &&
                                        cursor != null &&
                                        message.id.compareTo(cursor) <= 0;
                                  }).length
                                : null,
                            onRetry: message.status == MessageStatus.failed
                                ? () => controller.retryMessage(message.id)
                                : null,
                            onSenderProfile: isMine
                                ? null
                                : () => widget.onOpenProfile?.call(
                                    message.senderId,
                                  ),
                            onOpenPost: widget.onOpenPost,
                          ),
                        ],
                      );
                    },
                  ),
                ),
        ),
        ChatInputBar(
          replyingTo: controller.replyingTo,
          replyingToName:
              controller.replyingTo?.senderId == controller.currentUserId
              ? 'chính bạn'
              : user.displayName,
          onCancelReply: controller.cancelReply,
          onSendText: controller.sendText,
          onSendImage: controller.sendImage,
          onTypingChanged: controller.typingChanged,
        ),
      ],
    );

    if (widget.embedded) {
      return ColoredBox(
        key: const ValueKey('chat-area-panel'),
        color: Theme.of(context).scaffoldBackgroundColor,
        child: content,
      );
    }
    return Scaffold(
      key: const ValueKey('chat-screen'),
      body: SafeArea(child: content),
    );
  }
}

class _DateSeparator extends StatelessWidget {
  const _DateSeparator({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Row(
        children: [
          const Expanded(child: Divider()),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const Expanded(child: Divider()),
        ],
      ),
    );
  }
}

class _MessageSearchBar extends StatelessWidget {
  const _MessageSearchBar({
    required this.controller,
    required this.resultCount,
    required this.onChanged,
    required this.onClose,
  });

  final TextEditingController controller;
  final int resultCount;
  final ValueChanged<String> onChanged;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      child: Row(
        children: [
          Expanded(
            child: TextField(
              key: const ValueKey('chat-message-search-field'),
              controller: controller,
              autofocus: true,
              onChanged: onChanged,
              decoration: const InputDecoration(
                hintText: 'Tìm trong cuộc trò chuyện...',
                prefixIcon: Icon(Icons.search_rounded),
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text('$resultCount kết quả'),
          IconButton(
            tooltip: 'Đóng tìm kiếm',
            onPressed: onClose,
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
    );
  }
}

class _TypingIndicator extends StatelessWidget {
  const _TypingIndicator({required this.userName});

  final String userName;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(AppRadius.large),
              ),
              child: const Text('●  ●  ●', style: TextStyle(letterSpacing: 2)),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              '$userName đang nhập...',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoMessagesFound extends StatelessWidget {
  const _NoMessagesFound();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        'Không tìm thấy tin nhắn',
        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    );
  }
}
