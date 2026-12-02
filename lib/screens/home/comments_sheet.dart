import 'package:flutter/material.dart';

import '../../core/repositories/repository_models.dart';
import '../../models/post.dart';
import '../../models/suggested_creator.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/user_avatar.dart';
import '../../widgets/mention_autocomplete_field.dart';
import '../../widgets/clickable_post_text.dart';

class CommentsSheet extends StatefulWidget {
  const CommentsSheet({
    super.key,
    required this.post,
    required this.getComments,
    required this.addComment,
    this.errorMessage,
    this.onOpenProfile,
    this.mentionSuggestions,
  });
  final Post post;
  final Future<List<CommentSummary>> Function(String postId) getComments;
  final Future<CommentSummary?> Function(String postId, String content)
  addComment;
  final String? Function()? errorMessage;
  final ValueChanged<String>? onOpenProfile;
  final Future<List<SuggestedCreator>> Function(String query)?
  mentionSuggestions;

  @override
  State<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<CommentsSheet> {
  final _input = TextEditingController();
  List<CommentSummary> _comments = const [];
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final comments = await widget.getComments(widget.post.id);
      if (mounted) setState(() => _comments = comments);
    } catch (_) {
      if (mounted) setState(() => _error = 'Không thể tải bình luận');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    final content = _input.text.trim();
    if (content.isEmpty || _sending) return;
    setState(() => _sending = true);
    final comment = await widget.addComment(widget.post.id, content);
    if (!mounted) return;
    setState(() {
      _sending = false;
      if (comment != null) {
        _comments = [..._comments, comment];
        _input.clear();
        _error = null;
      } else {
        _error = widget.errorMessage?.call() ?? 'Không thể gửi bình luận';
      }
    });
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SizedBox(
      height: MediaQuery.sizeOf(context).height * .78,
      child: Column(
        key: const ValueKey('comments-sheet'),
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Text(
                  'Bình luận',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null && _comments.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!),
                        TextButton(
                          onPressed: _load,
                          child: const Text('Thử lại'),
                        ),
                      ],
                    ),
                  )
                : _comments.isEmpty
                ? const Center(child: Text('Chưa có bình luận nào'))
                : ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    itemCount: _comments.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.md),
                    itemBuilder: (context, index) {
                      final comment = _comments[index];
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          InkWell(
                            key: ValueKey('comment-author-${comment.userId}'),
                            mouseCursor: SystemMouseCursors.click,
                            onTap: comment.userId.isEmpty
                                ? null
                                : () => widget.onOpenProfile?.call(
                                    comment.userId,
                                  ),
                            borderRadius: BorderRadius.circular(20),
                            child: UserAvatar(
                              imageUrl: comment.authorAvatarUrl,
                              size: 36,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Theme.of(
                                  context,
                                ).colorScheme.surfaceContainer,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(AppSpacing.sm),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    InkWell(
                                      mouseCursor: SystemMouseCursors.click,
                                      onTap: comment.userId.isEmpty
                                          ? null
                                          : () => widget.onOpenProfile?.call(
                                              comment.userId,
                                            ),
                                      child: Text(
                                        comment.authorName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    ClickablePostText(
                                      text: comment.content,
                                      mentionUserIds: comment.mentionUserIds,
                                      onMention: widget.onOpenProfile,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.sm + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Row(
              children: [
                Expanded(
                  child: MentionAutocompleteField(
                    fieldKey: const ValueKey('comment-input'),
                    controller: _input,
                    suggestions: widget.mentionSuggestions,
                    hintText: 'Viết bình luận...',
                    onSubmitted: (_) => _send(),
                  ),
                ),
                IconButton.filled(
                  key: const ValueKey('send-comment-button'),
                  onPressed: _sending ? null : _send,
                  icon: const Icon(Icons.send_rounded),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
