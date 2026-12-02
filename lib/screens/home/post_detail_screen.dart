import 'package:flutter/material.dart';
import '../../core/repositories/post_repository.dart';
import '../../models/post.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/post_card.dart';

class PostDetailScreen extends StatefulWidget {
  const PostDetailScreen({
    super.key,
    required this.repository,
    required this.postId,
    this.onOpenProfile,
    this.onOpenHashtag,
  });
  final PostRepository repository;
  final String postId;
  final ValueChanged<String>? onOpenProfile;
  final ValueChanged<String>? onOpenHashtag;
  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  Post? post;
  String? error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final value = await widget.repository.getPost(widget.postId);
      if (mounted) setState(() => post = value);
    } catch (_) {
      if (mounted) setState(() => error = 'Không thể tải bài viết.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Bài viết')),
    body: error != null
        ? Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(error!),
                FilledButton(onPressed: _load, child: const Text('Thử lại')),
              ],
            ),
          )
        : post == null
        ? const Center(child: CircularProgressIndicator())
        : ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              PostCard(
                post: post!,
                onAuthor: () => widget.onOpenProfile?.call(post!.authorId),
                onHashtag: widget.onOpenHashtag,
                onMention: widget.onOpenProfile,
                onLike: () async {
                  if (post!.isLiked) {
                    await widget.repository.unlikePost(post!.id);
                  } else {
                    await widget.repository.likePost(post!.id);
                  }
                  _load();
                },
                onSave: () async {
                  if (post!.isSaved) {
                    await widget.repository.unsavePost(post!.id);
                  } else {
                    await widget.repository.savePost(post!.id);
                  }
                  _load();
                },
              ),
            ],
          ),
  );
}
