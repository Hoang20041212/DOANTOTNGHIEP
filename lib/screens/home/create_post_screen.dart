import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/repositories/media_repository.dart';
import '../../core/repositories/repository_models.dart';
import '../../data/feed_controller.dart';
import '../../data/media_upload_controller.dart';
import '../../models/media_asset.dart';
import '../../models/suggested_creator.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/mention_autocomplete_field.dart';

class CreatePostScreen extends StatefulWidget {
  const CreatePostScreen({
    super.key,
    required this.controller,
    this.mediaRepository,
    this.mentionSuggestions,
  });
  final FeedController controller;
  final MediaRepository? mediaRepository;
  final Future<List<SuggestedCreator>> Function(String query)?
  mentionSuggestions;

  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  final _content = TextEditingController();
  final _selected = <SelectedMedia>[];
  final _uploaded = <MediaAsset>[];
  PostVisibility _visibility = PostVisibility.public;
  bool _submitting = false;
  String? _error;
  late final MediaUploadController? _uploader;

  @override
  void initState() {
    super.initState();
    final repository = widget.mediaRepository;
    _uploader = repository == null ? null : MediaUploadController(repository);
    _uploader?.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _content.dispose();
    _uploader?.removeListener(_refresh);
    _uploader?.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    final uploader = _uploader;
    if (uploader == null) return;
    uploader.selecting();
    final files = await ImagePicker().pickMultiImage(imageQuality: 92);
    if (!mounted) return;
    setState(() {
      _selected.addAll(
        files
            .take(10 - _selected.length)
            .map((file) => SelectedMedia(file: file, type: MediaType.image)),
      );
      _uploaded.clear();
    });
    uploader.idle();
  }

  Future<void> _pickVideo() async {
    final uploader = _uploader;
    if (uploader == null || _selected.isNotEmpty) return;
    uploader.selecting();
    final file = await ImagePicker().pickVideo(source: ImageSource.gallery);
    if (!mounted) return;
    if (file != null) {
      setState(() {
        _selected.add(SelectedMedia(file: file, type: MediaType.video));
        _uploaded.clear();
      });
    }
    uploader.idle();
  }

  Future<void> _submit() async {
    final content = _content.text.trim();
    if (content.isEmpty && _selected.isEmpty) {
      setState(() => _error = 'Vui lòng nhập nội dung hoặc chọn media');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    final uploader = _uploader;
    if (_uploaded.length != _selected.length && uploader != null) {
      _uploaded.clear();
      for (final selection in _selected) {
        final media = await uploader.upload(selection);
        if (!mounted) return;
        if (media == null) {
          setState(() {
            _submitting = false;
            _error = uploader.error ?? 'Không thể upload media. Hãy thử lại.';
          });
          return;
        }
        _uploaded.add(media);
      }
    }
    final success = await widget.controller.createPost(
      CreatePostInput(
        content: content,
        visibility: _visibility,
        mediaIds: _uploaded.map((item) => item.id).toList(growable: false),
      ),
    );
    if (!mounted) return;
    if (success) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _submitting = false;
        _error = widget.controller.error ?? 'Không thể đăng bài';
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    key: const ValueKey('create-post-screen'),
    appBar: AppBar(
      title: const Text('Tạo bài viết'),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: AppSpacing.md),
          child: FilledButton(
            key: const ValueKey('submit-post-button'),
            onPressed: _submitting ? null : _submit,
            child: _submitting
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Đăng'),
          ),
        ),
      ],
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            MentionAutocompleteField(
              fieldKey: const ValueKey('post-content-field'),
              controller: _content,
              suggestions: widget.mentionSuggestions,
              autofocus: true,
              minLines: 4,
              maxLines: 12,
              maxLength: 5000,
              hintText: 'Bạn đang nghĩ gì?',
            ),
            if (_selected.isNotEmpty) ...[
              SizedBox(
                height: 180,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _selected.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: AppSpacing.sm),
                  itemBuilder: (context, index) => SizedBox(
                    width: 180,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: _selected[index].type == MediaType.image
                              ? FutureBuilder(
                                  future: _selected[index].file.readAsBytes(),
                                  builder: (context, snapshot) =>
                                      snapshot.hasData
                                      ? Image.memory(
                                          snapshot.data!,
                                          fit: BoxFit.cover,
                                        )
                                      : const Center(
                                          child: CircularProgressIndicator(),
                                        ),
                                )
                              : const ColoredBox(
                                  color: Colors.black12,
                                  child: Center(
                                    child: Icon(Icons.play_circle, size: 56),
                                  ),
                                ),
                        ),
                        Positioned(
                          right: 4,
                          top: 4,
                          child: IconButton.filled(
                            tooltip: 'Bỏ media',
                            onPressed: _submitting
                                ? null
                                : () => setState(() {
                                    _selected.removeAt(index);
                                    _uploaded.clear();
                                  }),
                            icon: const Icon(Icons.close, size: 18),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            if (widget.mediaRepository != null)
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  OutlinedButton.icon(
                    key: const ValueKey('pick-post-images'),
                    onPressed:
                        _submitting ||
                            _selected.any((m) => m.type == MediaType.video)
                        ? null
                        : _pickImages,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Chọn ảnh'),
                  ),
                  OutlinedButton.icon(
                    key: const ValueKey('pick-post-video'),
                    onPressed: _submitting || _selected.isNotEmpty
                        ? null
                        : _pickVideo,
                    icon: const Icon(Icons.video_library_outlined),
                    label: const Text('Chọn video'),
                  ),
                ],
              ),
            if (_uploader?.state == UploadState.uploading) ...[
              const SizedBox(height: AppSpacing.md),
              LinearProgressIndicator(value: _uploader?.progress),
              Text(
                'Đang upload ${((_uploader?.progress ?? 0) * 100).round()}%',
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<PostVisibility>(
              key: const ValueKey('post-visibility-field'),
              initialValue: _visibility,
              decoration: const InputDecoration(labelText: 'Quyền riêng tư'),
              items: const [
                DropdownMenuItem(
                  value: PostVisibility.public,
                  child: Text('Công khai'),
                ),
                DropdownMenuItem(
                  value: PostVisibility.followers,
                  child: Text('Người theo dõi'),
                ),
                DropdownMenuItem(
                  value: PostVisibility.private,
                  child: Text('Chỉ mình tôi'),
                ),
              ],
              onChanged: (value) => setState(() => _visibility = value!),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                _error!,
                key: const ValueKey('create-post-error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              if (_uploader?.state == UploadState.error)
                TextButton(onPressed: _submit, child: const Text('Thử lại')),
            ],
          ],
        ),
      ),
    ),
  );
}
