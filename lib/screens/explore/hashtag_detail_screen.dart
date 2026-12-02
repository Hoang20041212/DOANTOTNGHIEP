import 'package:flutter/material.dart';

import '../../data/explore_controller.dart';
import '../../models/discovery.dart';
import '../../models/post.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/post_card.dart';

class HashtagDetailScreen extends StatefulWidget {
  const HashtagDetailScreen({
    super.key,
    required this.name,
    required this.controller,
    this.onOpenProfile,
    this.onOpenHashtag,
  });
  final String name;
  final ExploreController controller;
  final ValueChanged<String>? onOpenProfile;
  final ValueChanged<String>? onOpenHashtag;

  @override
  State<HashtagDetailScreen> createState() => _HashtagDetailScreenState();
}

class _HashtagDetailScreenState extends State<HashtagDetailScreen> {
  HashtagPage? _page;
  String _sort = 'top';
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final page = await widget.controller.getHashtag(widget.name, sort: _sort);
      if (mounted) setState(() => _page = page);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    key: const ValueKey('hashtag-detail-screen'),
    appBar: AppBar(title: Text('#${widget.name}')),
    body: _error != null
        ? Center(
            child: FilledButton(onPressed: _load, child: const Text('Thử lại')),
          )
        : _page == null
        ? const Center(child: CircularProgressIndicator())
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                Text(
                  '#${_page!.hashtag.name}',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text('${_page!.hashtag.postCount} bài viết'),
                const SizedBox(height: AppSpacing.md),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'top', label: Text('Nổi bật')),
                    ButtonSegment(value: 'recent', label: Text('Mới nhất')),
                  ],
                  selected: {_sort},
                  onSelectionChanged: (value) {
                    _sort = value.first;
                    _page = null;
                    _load();
                  },
                ),
                const SizedBox(height: AppSpacing.lg),
                if (_page!.posts.isEmpty)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(40),
                      child: Text('Chưa có bài viết khả dụng'),
                    ),
                  ),
                ..._page!.posts.map(
                  (Post post) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: PostCard(
                      post: post,
                      onAuthor: () => widget.onOpenProfile?.call(post.authorId),
                      onComment: null,
                      onShare: null,
                      onHashtag: widget.onOpenHashtag,
                      onMention: widget.onOpenProfile,
                    ),
                  ),
                ),
              ],
            ),
          ),
  );
}
