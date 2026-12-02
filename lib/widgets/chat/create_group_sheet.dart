import 'package:flutter/material.dart';

import '../../models/chat_user.dart';
import '../../theme/app_spacing.dart';
import '../user_avatar.dart';

class CreateGroupSheet extends StatefulWidget {
  const CreateGroupSheet({
    super.key,
    required this.users,
    required this.onCreate,
  });

  final List<ChatUser> users;
  final Future<void> Function(String name, List<String> memberIds) onCreate;

  @override
  State<CreateGroupSheet> createState() => _CreateGroupSheetState();
}

class _CreateGroupSheetState extends State<CreateGroupSheet> {
  final _name = TextEditingController();
  final _query = TextEditingController();
  final Set<String> _selected = {};
  bool _submitting = false;

  @override
  void dispose() {
    _name.dispose();
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _query.text.trim().toLowerCase();
    final users = widget.users
        .where(
          (user) =>
              query.isEmpty ||
              '${user.displayName} ${user.username}'.toLowerCase().contains(
                query,
              ),
        )
        .toList();
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .78,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Tạo nhóm',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w900),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              TextField(
                key: const ValueKey('group-name-field'),
                controller: _name,
                maxLength: 80,
                decoration: const InputDecoration(
                  labelText: 'Tên nhóm',
                  prefixIcon: Icon(Icons.groups_rounded),
                ),
                onChanged: (_) => setState(() {}),
              ),
              TextField(
                controller: _query,
                decoration: const InputDecoration(
                  hintText: 'Tìm thành viên',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Đã chọn ${_selected.length}/49',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: AppSpacing.xs),
              Expanded(
                child: ListView.builder(
                  itemCount: users.length,
                  itemBuilder: (context, index) {
                    final user = users[index];
                    return CheckboxListTile(
                      key: ValueKey('group-member-${user.id}'),
                      value: _selected.contains(user.id),
                      secondary: UserAvatar(imageUrl: user.avatarUrl, size: 38),
                      title: Text(user.displayName),
                      subtitle: Text(user.username),
                      onChanged:
                          _selected.length >= 49 && !_selected.contains(user.id)
                          ? null
                          : (value) => setState(
                              () => value == true
                                  ? _selected.add(user.id)
                                  : _selected.remove(user.id),
                            ),
                    );
                  },
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const ValueKey('create-group-submit'),
                  onPressed:
                      _submitting ||
                          _name.text.trim().length < 2 ||
                          _selected.length < 2
                      ? null
                      : () async {
                          setState(() => _submitting = true);
                          try {
                            await widget.onCreate(
                              _name.text.trim(),
                              _selected.toList(),
                            );
                          } finally {
                            if (mounted) setState(() => _submitting = false);
                          }
                        },
                  icon: _submitting
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.group_add_rounded),
                  label: const Text('Tạo nhóm'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
