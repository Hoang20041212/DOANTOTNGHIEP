import 'package:flutter/material.dart';

import '../../data/profile_controller.dart';
import '../../core/routing/profile_navigation.dart';
import '../../models/user_profile.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/user_avatar.dart';

enum ConnectionType { followers, following }

class FollowersScreen extends StatefulWidget {
  const FollowersScreen({
    super.key,
    required this.controller,
    required this.profileId,
    this.type = ConnectionType.followers,
  });

  final ProfileController controller;
  final String profileId;
  final ConnectionType type;

  @override
  State<FollowersScreen> createState() => _FollowersScreenState();
}

class _FollowersScreenState extends State<FollowersScreen> {
  String _query = '';

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_refresh);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.controller.loadConnections(
        widget.profileId,
        followers: widget.type == ConnectionType.followers,
      );
    });
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.controller.removeListener(_refresh);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final source = widget.type == ConnectionType.followers
        ? widget.controller.followersFor(widget.profileId)
        : widget.controller.followingFor(widget.profileId);
    final query = _query.trim().toLowerCase();
    final users = source.where((profile) {
      return query.isEmpty ||
          '${profile.displayName} ${profile.username}'.toLowerCase().contains(
            query,
          );
    }).toList();
    final title = widget.type == ConnectionType.followers
        ? 'Người theo dõi'
        : 'Đang theo dõi';

    return Scaffold(
      key: const ValueKey('followers-screen'),
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: TextField(
                  key: const ValueKey('followers-search'),
                  onChanged: (value) => setState(() => _query = value),
                  decoration: const InputDecoration(
                    hintText: 'Tìm người dùng...',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
              ),
              Expanded(
                child: users.isEmpty
                    ? const Center(child: Text('Không tìm thấy người dùng'))
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          0,
                          AppSpacing.md,
                          AppSpacing.lg,
                        ),
                        itemCount: users.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.xs),
                        itemBuilder: (context, index) => _ConnectionTile(
                          profile: users[index],
                          onProfile: () => ProfileNavigation.open(
                            context,
                            userId: users[index].id,
                            controller: widget.controller,
                          ),
                          onFollow: () =>
                              widget.controller.toggleFollow(users[index].id),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConnectionTile extends StatelessWidget {
  const _ConnectionTile({
    required this.profile,
    required this.onProfile,
    required this.onFollow,
  });

  final UserProfile profile;
  final VoidCallback onProfile;
  final VoidCallback onFollow;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      key: ValueKey('connection-${profile.id}'),
      mouseCursor: SystemMouseCursors.click,
      onTap: onProfile,
      leading: UserAvatar(imageUrl: profile.avatarUrl, size: 48),
      title: Row(
        children: [
          Flexible(
            child: Text(
              profile.displayName,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          if (profile.isVerified) ...[
            const SizedBox(width: AppSpacing.xs),
            Icon(
              Icons.auto_awesome_rounded,
              size: 15,
              color: Theme.of(context).colorScheme.primary,
            ),
          ],
        ],
      ),
      subtitle: Text(profile.username),
      trailing: profile.isCurrentUser
          ? null
          : OutlinedButton(
              onPressed: onFollow,
              child: Text(profile.isFollowing ? 'Đang theo dõi' : 'Theo dõi'),
            ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.large),
      ),
    );
  }
}
