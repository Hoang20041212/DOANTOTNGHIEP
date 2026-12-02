import 'package:flutter/material.dart';

import '../../data/chat_controller.dart';
import '../../models/conversation.dart';
import '../../theme/app_spacing.dart';
import '../user_avatar.dart';

class GroupInfoPanel extends StatelessWidget {
  const GroupInfoPanel({
    super.key,
    required this.controller,
    required this.conversation,
    this.onLeft,
  });

  final ChatController controller;
  final Conversation conversation;
  final VoidCallback? onLeft;

  Future<void> _rename(BuildContext context) async {
    final field = TextEditingController(text: conversation.displayName);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Đổi tên nhóm'),
        content: TextField(controller: field, autofocus: true, maxLength: 80),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, field.text.trim()),
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    field.dispose();
    if (name != null && name.length >= 2) {
      await controller.renameGroup(conversation.id, name);
    }
  }

  Future<void> _addMembers(BuildContext context) async {
    final existing = conversation.members.map((user) => user.id).toSet();
    final candidates = controller.users
        .where(
          (user) =>
              !existing.contains(user.id) &&
              user.id != controller.currentUserId,
        )
        .toList();
    final selected = <String>{};
    final result = await showDialog<List<String>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Thêm thành viên'),
          content: SizedBox(
            width: 420,
            height: 420,
            child: candidates.isEmpty
                ? const Center(child: Text('Không còn người để thêm'))
                : ListView(
                    children: candidates
                        .map(
                          (user) => CheckboxListTile(
                            value: selected.contains(user.id),
                            title: Text(user.displayName),
                            subtitle: Text(user.username),
                            onChanged: (value) => setState(
                              () => value == true
                                  ? selected.add(user.id)
                                  : selected.remove(user.id),
                            ),
                          ),
                        )
                        .toList(),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: selected.isEmpty
                  ? null
                  : () => Navigator.pop(context, selected.toList()),
              child: const Text('Thêm'),
            ),
          ],
        ),
      ),
    );
    if (result != null) {
      await controller.addGroupMembers(conversation.id, result);
    }
  }

  Future<void> _memberAction(
    BuildContext context,
    String action,
    String userId,
  ) async {
    if (action == 'promote') {
      await controller.setGroupAdmin(conversation.id, userId, enabled: true);
    }
    if (action == 'demote') {
      await controller.setGroupAdmin(conversation.id, userId, enabled: false);
    }
    if (action == 'remove') {
      await controller.removeGroupMember(conversation.id, userId);
    }
    if (action == 'owner') {
      await controller.transferGroupOwner(conversation.id, userId);
    }
  }

  Future<void> _leave(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rời nhóm?'),
        content: Text(
          conversation.isOwner
              ? 'Hãy chuyển quyền chủ nhóm trước khi rời.'
              : 'Bạn sẽ không còn xem được tin nhắn của nhóm.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: conversation.isOwner
                ? null
                : () => Navigator.pop(context, true),
            child: const Text('Rời nhóm'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await controller.leaveGroup(conversation.id);
      onLeft?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      key: const ValueKey('group-info-panel'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Center(
          child: CircleAvatar(
            radius: 42,
            backgroundImage: conversation.avatarUrl?.isNotEmpty == true
                ? NetworkImage(conversation.avatarUrl!)
                : null,
            child: conversation.avatarUrl?.isNotEmpty == true
                ? null
                : const Icon(Icons.groups_rounded, size: 42),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          conversation.displayName,
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
        ),
        Text(
          '${conversation.memberCount} thành viên',
          textAlign: TextAlign.center,
        ),
        if (conversation.canManage) ...[
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            onPressed: () => _rename(context),
            icon: const Icon(Icons.edit_rounded),
            label: const Text('Đổi tên'),
          ),
          OutlinedButton.icon(
            onPressed: () => controller.updateGroupAvatar(conversation.id),
            icon: const Icon(Icons.add_a_photo_rounded),
            label: const Text('Đổi ảnh nhóm'),
          ),
          OutlinedButton.icon(
            onPressed: () => _addMembers(context),
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: const Text('Thêm thành viên'),
          ),
        ],
        const Divider(height: 32),
        Text(
          'Thành viên',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
        ),
        ...conversation.members.map(
          (member) => ListTile(
            contentPadding: EdgeInsets.zero,
            leading: UserAvatar(
              imageUrl: member.avatarUrl,
              size: 38,
              showOnline: member.isOnline,
            ),
            title: Text(member.displayName),
            subtitle: Text(
              member.role == 'owner'
                  ? 'Chủ nhóm'
                  : member.role == 'admin'
                  ? 'Quản trị viên'
                  : member.username,
            ),
            trailing:
                conversation.canManage &&
                    member.id != controller.currentUserId &&
                    member.role != 'owner'
                ? PopupMenuButton<String>(
                    onSelected: (action) =>
                        _memberAction(context, action, member.id),
                    itemBuilder: (_) => [
                      if (conversation.isOwner && member.role == 'member')
                        const PopupMenuItem(
                          value: 'promote',
                          child: Text('Thêm làm quản trị viên'),
                        ),
                      if (conversation.isOwner && member.role == 'admin')
                        const PopupMenuItem(
                          value: 'demote',
                          child: Text('Gỡ quyền quản trị'),
                        ),
                      if (conversation.isOwner)
                        const PopupMenuItem(
                          value: 'owner',
                          child: Text('Chuyển quyền chủ nhóm'),
                        ),
                      const PopupMenuItem(
                        value: 'remove',
                        child: Text('Xóa khỏi nhóm'),
                      ),
                    ],
                  )
                : null,
          ),
        ),
        const Divider(height: 32),
        TextButton.icon(
          onPressed: () => _leave(context),
          icon: const Icon(Icons.logout_rounded),
          label: const Text('Rời nhóm'),
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
          ),
        ),
      ],
    );
  }
}
