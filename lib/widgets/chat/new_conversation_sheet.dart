import 'package:flutter/material.dart';

import '../../models/chat_user.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../user_avatar.dart';

class NewConversationSheet extends StatefulWidget {
  const NewConversationSheet({
    super.key,
    required this.users,
    required this.onSelected,
    this.onCreateGroup,
  });

  final List<ChatUser> users;
  final ValueChanged<ChatUser> onSelected;
  final VoidCallback? onCreateGroup;

  @override
  State<NewConversationSheet> createState() => _NewConversationSheetState();
}

class _NewConversationSheetState extends State<NewConversationSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_handleSearchChanged);
  }

  void _handleSearchChanged() {
    if (mounted && _query != _searchController.text) {
      setState(() => _query = _searchController.text);
    }
  }

  @override
  void dispose() {
    _searchController
      ..removeListener(_handleSearchChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final users = widget.users.where((user) {
      final query = _query.trim().toLowerCase();
      return query.isEmpty ||
          '${user.displayName} ${user.username}'.toLowerCase().contains(query);
    }).toList();

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .82,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Tin nhắn mới',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
              ),
              if (widget.onCreateGroup != null) ...[
                const SizedBox(height: AppSpacing.sm),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    key: const ValueKey('new-group-option'),
                    onPressed: widget.onCreateGroup,
                    icon: const Icon(Icons.groups_rounded),
                    label: const Text('Tạo nhóm'),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              TextField(
                key: const ValueKey('new-conversation-search'),
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Tìm người dùng...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Gợi ý',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: AppSpacing.sm),
              Expanded(
                child: users.isEmpty
                    ? const Center(child: Text('Không tìm thấy người dùng'))
                    : ListView.builder(
                        itemCount: users.length,
                        itemBuilder: (context, index) {
                          final user = users[index];
                          return ListTile(
                            key: ValueKey('new-conversation-user-${user.id}'),
                            onTap: () => widget.onSelected(user),
                            leading: UserAvatar(
                              imageUrl: user.avatarUrl,
                              showOnline: user.isOnline,
                            ),
                            title: Text(
                              user.displayName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(user.username),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                AppRadius.large,
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
