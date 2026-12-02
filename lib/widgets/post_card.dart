import 'package:flutter/material.dart';

import '../models/post.dart';
import '../core/performance/performance_probe.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_theme.dart';
import 'network_media.dart';
import 'user_avatar.dart';
import 'clickable_post_text.dart';

class PostCard extends StatefulWidget {
  const PostCard({
    super.key,
    required this.post,
    this.onComment,
    this.onShare,
    this.onLike,
    this.onSave,
    this.onAuthor,
    this.onDelete,
    this.onHashtag,
    this.onMention,
  });

  final Post post;
  final VoidCallback? onComment;
  final VoidCallback? onShare;
  final VoidCallback? onLike;
  final VoidCallback? onSave;
  final VoidCallback? onAuthor;
  final VoidCallback? onDelete;
  final ValueChanged<String>? onHashtag;
  final ValueChanged<String>? onMention;

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  late bool _localLiked;
  late bool _localSaved;
  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    _localLiked = widget.post.isLiked;
    _localSaved = widget.post.isSaved;
  }

  bool get _liked => widget.onLike == null ? _localLiked : widget.post.isLiked;
  bool get _saved => widget.onSave == null ? _localSaved : widget.post.isSaved;

  void _like() {
    if (widget.onLike != null) {
      widget.onLike!();
    } else {
      setState(() => _localLiked = !_localLiked);
    }
  }

  void _save() {
    if (widget.onSave != null) {
      widget.onSave!();
    } else {
      setState(() => _localSaved = !_localSaved);
    }
  }

  String _count(int value) {
    if (value < 1000) return '$value';
    final result = value / 1000;
    return '${result.toStringAsFixed(result >= 10 ? 0 : 1)}K';
  }

  @override
  Widget build(BuildContext context) {
    PerformanceProbe.markBuild('PostCard:${widget.post.id}');
    final post = widget.post;
    final colors = Theme.of(context).colorScheme;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AppRadius.extraLarge),
          border: Border.all(
            color: _hovered
                ? colors.primary.withValues(alpha: .28)
                : colors.outlineVariant.withValues(alpha: .72),
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.extraLarge),
          child: Material(
            color: Colors.transparent,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (post.postType == 'repost')
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.sm,
                      AppSpacing.md,
                      0,
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.repeat_rounded, size: 16),
                        const SizedBox(width: 6),
                        Text(
                          '${post.userName} đã đăng lại',
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    children: [
                      InkWell(
                        onTap: widget.onAuthor,
                        borderRadius: BorderRadius.circular(24),
                        child: UserAvatar(imageUrl: post.avatarUrl, size: 44),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: InkWell(
                          onTap: widget.onAuthor,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      post.userName,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  if (post.isVerified) ...[
                                    const SizedBox(width: AppSpacing.xs),
                                    Icon(
                                      Icons.verified_rounded,
                                      size: 16,
                                      color: colors.primary,
                                    ),
                                  ],
                                ],
                              ),
                              Text(
                                '${post.userHandle} · ${post.timeAgo}',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: colors.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (widget.onDelete != null)
                        PopupMenuButton<String>(
                          tooltip: 'Tùy chọn bài viết',
                          onSelected: (value) {
                            if (value == 'delete') widget.onDelete!();
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'delete',
                              child: Text('Xóa bài viết'),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                if (post.content.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      0,
                      AppSpacing.md,
                      AppSpacing.md,
                    ),
                    child: ClickablePostText(
                      text: post.content,
                      mentionUserIds: post.mentionUserIds,
                      onHashtag: widget.onHashtag,
                      onMention: widget.onMention,
                      style: const TextStyle(fontSize: 15, height: 1.48),
                    ),
                  ),
                if (post.postType != 'normal')
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    child: _OriginalPostPreview(post: post),
                  ),
                if (post.mediaUrl.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.large),
                      child: AspectRatio(
                        aspectRatio: 4 / 3,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            NetworkMedia(url: post.mediaUrl, targetWidth: 960),
                            if (post.mediaType == PostMediaType.video)
                              const Center(
                                child: CircleAvatar(
                                  radius: 30,
                                  backgroundColor: Colors.black54,
                                  child: Icon(
                                    Icons.play_arrow_rounded,
                                    size: 34,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: Row(
                    children: [
                      _ActionButton(
                        tooltip: _liked ? 'Bỏ thích' : 'Thích',
                        icon: _liked
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        label: _count(post.likeCount),
                        color: _liked ? AppTheme.like : null,
                        onPressed: _like,
                      ),
                      _ActionButton(
                        tooltip: 'Bình luận',
                        icon: Icons.chat_bubble_outline_rounded,
                        label: _count(post.commentCount),
                        onPressed: widget.onComment,
                      ),
                      _ActionButton(
                        tooltip: 'Chia sẻ',
                        icon: Icons.ios_share_rounded,
                        label: _count(post.shareCount),
                        onPressed: widget.onShare,
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: _saved ? 'Bỏ lưu bài viết' : 'Lưu bài viết',
                        onPressed: _save,
                        color: _saved ? colors.primary : null,
                        icon: Icon(
                          _saved
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OriginalPostPreview extends StatelessWidget {
  const _OriginalPostPreview({required this.post});
  final Post post;

  @override
  Widget build(BuildContext context) {
    final original = post.originalPost;
    if (post.originalAvailable != true || original == null) {
      return Container(
        key: const ValueKey('original-post-unavailable'),
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
          borderRadius: BorderRadius.circular(AppRadius.large),
        ),
        child: const Text('Nội dung gốc không còn khả dụng.'),
      );
    }
    return Container(
      key: ValueKey('original-post-${original.id}'),
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(AppRadius.large),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${original.userName} ${original.userHandle}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          if (original.content.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              original.content,
              maxLines: 5,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          if (original.mediaUrl.isNotEmpty) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.medium),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: NetworkMedia(url: original.mediaUrl, targetWidth: 720),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.tooltip,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.color,
  });

  final String tooltip;
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: TextButton.icon(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor:
            color ?? Theme.of(context).colorScheme.onSurfaceVariant,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        visualDensity: VisualDensity.compact,
      ),
      icon: Icon(icon, size: 21),
      label: Text(label),
    ),
  );
}
