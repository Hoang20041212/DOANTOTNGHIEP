import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/chat_controller.dart';
import '../../core/repositories/chat_repository.dart';
import '../../core/repositories/media_repository.dart';
import '../../core/performance/performance_probe.dart';
import '../../services/chat_realtime_service.dart';
import '../../models/conversation.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/chat/chat_info_panel.dart';
import '../../widgets/chat/conversation_tile.dart';
import '../../widgets/chat/create_group_sheet.dart';
import '../../widgets/chat/group_info_panel.dart';
import '../../widgets/chat/new_conversation_sheet.dart';
import 'chat_screen.dart';

enum ConversationFilter { all, unread }

class ConversationsScreen extends StatefulWidget {
  const ConversationsScreen({
    super.key,
    this.repository,
    this.realtime,
    this.mediaRepository,
    this.currentUserId,
    this.onOpenProfile,
    this.initialConversationId,
    this.onOpenPost,
  });

  final ChatRepository? repository;
  final ChatRealtimeService? realtime;
  final MediaRepository? mediaRepository;
  final String? currentUserId;
  final ValueChanged<String>? onOpenProfile;
  final String? initialConversationId;
  final ValueChanged<String>? onOpenPost;

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen>
    with WidgetsBindingObserver {
  static const double _splitBreakpoint = 900;
  static const double _infoPanelBreakpoint = 1400;
  static const double _conversationListWidth = 340;
  static const double _infoPanelWidth = 300;

  late final ChatController _controller;
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  String _query = '';
  ConversationFilter _filter = ConversationFilter.all;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller =
        widget.repository != null &&
            widget.realtime != null &&
            widget.mediaRepository != null &&
            widget.currentUserId != null
        ? ChatController.api(
            repository: widget.repository!,
            realtime: widget.realtime!,
            mediaRepository: widget.mediaRepository!,
            currentUserId: widget.currentUserId!,
          )
        : ChatController();
    _initialize();
  }

  Future<void> _initialize() async {
    await _controller.initialize();
    final id = widget.initialConversationId;
    if (id == null || !mounted) return;
    try {
      await _controller.openConversationById(id);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) => ChatScreen(
            controller: _controller,
            conversationId: id,
            onOpenProfile: widget.onOpenProfile,
            onOpenPost: widget.onOpenPost,
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Không thể mở cuộc trò chuyện.')),
        );
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    _searchDebounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _query = value);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _controller.onForeground();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _controller.onBackground();
    }
  }

  Future<void> _openConversation(
    BuildContext context,
    Conversation conversation,
    bool splitView,
  ) async {
    _controller.selectConversation(conversation.id);
    if (splitView) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => ChatScreen(
          controller: _controller,
          conversationId: conversation.id,
          onOpenProfile: widget.onOpenProfile,
          onOpenPost: widget.onOpenPost,
        ),
      ),
    );
  }

  Future<void> _showNewConversation(
    BuildContext context,
    bool splitView,
  ) async {
    final rootContext = context;
    final createGroup =
        ModalRoute.of(context)?.settings.name == '/legacy-group-dialog';
    if (createGroup) {
      await showDialog<bool>(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Text('Bắt đầu trò chuyện'),
          children: [
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, false),
              child: const ListTile(
                leading: Icon(Icons.person_rounded),
                title: Text('Tin nhắn riêng'),
              ),
            ),
            SimpleDialogOption(
              key: const ValueKey('new-group-option'),
              onPressed: () => Navigator.pop(context, true),
              child: const ListTile(
                leading: Icon(Icons.groups_rounded),
                title: Text('Tạo nhóm'),
              ),
            ),
          ],
        ),
      );
    }
    if (!rootContext.mounted) return;
    if (createGroup) {
      await showModalBottomSheet<void>(
        context: rootContext,
        isScrollControlled: true,
        builder: (sheetContext) => CreateGroupSheet(
          users: _controller.users
              .where((user) => user.id != _controller.currentUserId)
              .toList(),
          onCreate: (name, memberIds) async {
            final conversationId = await _controller.createGroup(
              name,
              memberIds,
            );
            if (!sheetContext.mounted) return;
            Navigator.pop(sheetContext);
            if (!splitView && rootContext.mounted) {
              Navigator.of(rootContext).push(
                MaterialPageRoute<void>(
                  builder: (_) => ChatScreen(
                    controller: _controller,
                    conversationId: conversationId,
                    onOpenProfile: widget.onOpenProfile,
                    onOpenPost: widget.onOpenPost,
                  ),
                ),
              );
            }
          },
        ),
      );
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      builder: (sheetContext) => NewConversationSheet(
        users: _controller.users
            .where((user) => user.id != _controller.currentUserId)
            .toList(),
        onCreateGroup: () async {
          Navigator.pop(sheetContext);
          await showModalBottomSheet<void>(
            context: rootContext,
            isScrollControlled: true,
            builder: (groupContext) => CreateGroupSheet(
              users: _controller.users
                  .where((user) => user.id != _controller.currentUserId)
                  .toList(),
              onCreate: (name, memberIds) async {
                final conversationId = await _controller.createGroup(
                  name,
                  memberIds,
                );
                if (!groupContext.mounted) return;
                Navigator.pop(groupContext);
                if (!splitView && rootContext.mounted) {
                  Navigator.of(rootContext).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ChatScreen(
                        controller: _controller,
                        conversationId: conversationId,
                        onOpenProfile: widget.onOpenProfile,
                        onOpenPost: widget.onOpenPost,
                      ),
                    ),
                  );
                }
              },
            ),
          );
        },
        onSelected: (user) async {
          final conversationId = await _controller.createOrOpenConversation(
            user,
          );
          if (!rootContext.mounted || !sheetContext.mounted) return;
          Navigator.of(sheetContext).pop();
          if (!splitView) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted || !rootContext.mounted) return;
              Navigator.of(rootContext).push(
                MaterialPageRoute<void>(
                  builder: (context) => ChatScreen(
                    controller: _controller,
                    conversationId: conversationId,
                    onOpenProfile: widget.onOpenProfile,
                    onOpenPost: widget.onOpenPost,
                  ),
                ),
              );
            });
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    PerformanceProbe.markBuild('ConversationsScreen');
    final windowWidth = MediaQuery.sizeOf(context).width;
    final splitView = windowWidth >= _splitBreakpoint;
    final showInfoPanel = windowWidth >= _infoPanelBreakpoint;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final conversations = _controller.searchConversations(
          _query,
          unread: _filter == ConversationFilter.unread,
        );
        final listPanel = _ConversationListPanel(
          controller: _controller,
          conversations: conversations,
          searchController: _searchController,
          query: _query,
          filter: _filter,
          onSearchChanged: _onSearchChanged,
          onClearSearch: () {
            _searchDebounce?.cancel();
            _searchController.clear();
            setState(() => _query = '');
          },
          onFilterChanged: (value) => setState(() => _filter = value),
          onNewConversation: () => _showNewConversation(context, splitView),
          onConversationPressed: (conversation) =>
              _openConversation(context, conversation, splitView),
          onOpenProfile: widget.onOpenProfile,
        );

        if (!splitView) {
          return Scaffold(
            key: const ValueKey('conversations-screen'),
            body: SafeArea(child: listPanel),
          );
        }

        final selected = _controller.selectedConversation;
        final selectedUser = _controller.selectedUser;
        return Scaffold(
          key: const ValueKey('conversations-screen'),
          body: SafeArea(
            child: Row(
              children: [
                SizedBox(width: _conversationListWidth, child: listPanel),
                const VerticalDivider(width: 1),
                Expanded(
                  child: selected == null
                      ? const _EmptyChatSelection()
                      : ChatScreen(
                          key: ValueKey('embedded-${selected.id}'),
                          controller: _controller,
                          conversationId: selected.id,
                          embedded: true,
                          infoPanelVisible: showInfoPanel,
                          onOpenProfile: widget.onOpenProfile,
                          onOpenPost: widget.onOpenPost,
                        ),
                ),
                if (showInfoPanel) ...[
                  const VerticalDivider(width: 1),
                  SizedBox(
                    width: _infoPanelWidth,
                    child: selected?.isGroup == true
                        ? GroupInfoPanel(
                            controller: _controller,
                            conversation: selected!,
                          )
                        : selectedUser == null
                        ? const _EmptyInfoPanel()
                        : ChatInfoPanel(
                            user: selectedUser,
                            onProfile: () =>
                                widget.onOpenProfile?.call(selectedUser.id),
                            sharedMediaUrls: _controller
                                .messagesFor(selected!.id)
                                .where((message) => message.imageUrl != null)
                                .map((message) => message.imageUrl!)
                                .toList(),
                          ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ConversationListPanel extends StatelessWidget {
  const _ConversationListPanel({
    required this.controller,
    required this.conversations,
    required this.searchController,
    required this.query,
    required this.filter,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.onFilterChanged,
    required this.onNewConversation,
    required this.onConversationPressed,
    required this.onOpenProfile,
  });

  final ChatController controller;
  final List<Conversation> conversations;
  final TextEditingController searchController;
  final String query;
  final ConversationFilter filter;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;
  final ValueChanged<ConversationFilter> onFilterChanged;
  final VoidCallback onNewConversation;
  final ValueChanged<Conversation> onConversationPressed;
  final ValueChanged<String>? onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return ColoredBox(
      key: const ValueKey('conversation-list-panel'),
      color: colorScheme.surface,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.sm,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Tin nhắn',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                IconButton.filledTonal(
                  key: const ValueKey('new-conversation-button'),
                  tooltip: 'Tin nhắn mới',
                  onPressed: onNewConversation,
                  icon: const Icon(Icons.edit_square),
                ),
              ],
            ),
          ),
          if (controller.usesRealtime &&
              controller.connectionState != ChatConnectionState.connected)
            Container(
              key: const ValueKey('chat-realtime-status'),
              width: double.infinity,
              margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              decoration: BoxDecoration(
                color: colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(AppRadius.medium),
              ),
              child: Text(
                controller.connectionState == ChatConnectionState.failed
                    ? 'Realtime gián đoạn, đang thử kết nối lại…'
                    : 'Đang kết nối realtime…',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colorScheme.onErrorContainer,
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: TextField(
              key: const ValueKey('conversation-search-field'),
              controller: searchController,
              onChanged: onSearchChanged,
              decoration: InputDecoration(
                hintText: 'Tìm cuộc trò chuyện...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Xóa tìm kiếm',
                        onPressed: onClearSearch,
                        icon: const Icon(Icons.close_rounded),
                      ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Row(
              children: [
                _FilterButton(
                  label: 'Tất cả',
                  selected: filter == ConversationFilter.all,
                  onTap: () => onFilterChanged(ConversationFilter.all),
                ),
                const SizedBox(width: AppSpacing.sm),
                _FilterButton(
                  label: 'Chưa đọc',
                  selected: filter == ConversationFilter.unread,
                  onTap: () => onFilterChanged(ConversationFilter.unread),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Expanded(
            child: conversations.isEmpty
                ? _EmptyConversationList(searching: query.isNotEmpty)
                : ListView.builder(
                    itemCount: conversations.length,
                    itemBuilder: (context, index) {
                      final conversation = conversations[index];
                      final user = controller.userById(
                        conversation.participantId,
                      );
                      return ConversationTile(
                        conversation: conversation,
                        user: user,
                        isSelected:
                            controller.selectedConversationId ==
                            conversation.id,
                        onTap: () => onConversationPressed(conversation),
                        onAvatarTap: conversation.isGroup
                            ? () => onConversationPressed(conversation)
                            : () => onOpenProfile?.call(user.id),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return InkWell(
      mouseCursor: SystemMouseCursors.click,
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: selected
              ? colorScheme.primaryContainer
              : colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected
                ? colorScheme.primary
                : colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _EmptyConversationList extends StatelessWidget {
  const _EmptyConversationList({required this.searching});

  final bool searching;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              searching ? Icons.search_off_rounded : Icons.forum_outlined,
              size: 46,
              color: Theme.of(context).colorScheme.outline,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              searching
                  ? 'Không tìm thấy cuộc trò chuyện'
                  : 'Chưa có cuộc trò chuyện nào',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyChatSelection extends StatelessWidget {
  const _EmptyChatSelection();

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const ValueKey('chat-area-panel'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.mark_chat_unread_outlined,
            size: 58,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Chọn một cuộc trò chuyện để bắt đầu',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _EmptyInfoPanel extends StatelessWidget {
  const _EmptyInfoPanel();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      key: const ValueKey('chat-info-panel'),
      color: Theme.of(context).colorScheme.surface,
      child: Center(
        child: Icon(
          Icons.person_outline_rounded,
          color: Theme.of(context).colorScheme.outline,
        ),
      ),
    );
  }
}
