import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/repositories/media_repository.dart';
import '../../data/media_upload_controller.dart';
import '../../data/moments_controller.dart';
import '../../models/media_asset.dart';
import '../../theme/app_spacing.dart';

class CreateMomentScreen extends StatefulWidget {
  const CreateMomentScreen({
    super.key,
    required this.controller,
    required this.mediaRepository,
  });
  final MomentsController controller;
  final MediaRepository mediaRepository;

  @override
  State<CreateMomentScreen> createState() => _CreateMomentScreenState();
}

class _CreateMomentScreenState extends State<CreateMomentScreen> {
  final _caption = TextEditingController();
  late final MediaUploadController _uploader;
  SelectedMedia? _selection;
  MediaAsset? _uploaded;
  bool _submitting = false;
  String? _error;
  String _visibility = 'public';

  @override
  void initState() {
    super.initState();
    _uploader = MediaUploadController(widget.mediaRepository)
      ..addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _caption.dispose();
    _uploader.removeListener(_refresh);
    _uploader.dispose();
    super.dispose();
  }

  Future<void> _pick(MediaType type) async {
    _uploader.selecting();
    final picker = ImagePicker();
    final file = type == MediaType.image
        ? await picker.pickImage(source: ImageSource.gallery, imageQuality: 92)
        : await picker.pickVideo(source: ImageSource.gallery);
    if (!mounted) return;
    setState(() {
      _selection = file == null ? null : SelectedMedia(file: file, type: type);
      _uploaded = null;
    });
    _uploader.idle();
  }

  Future<void> _submit() async {
    final selection = _selection;
    if (selection == null) {
      setState(() => _error = 'Vui lòng chọn ảnh hoặc video');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    _uploaded ??= await _uploader.upload(selection);
    if (!mounted) return;
    if (_uploaded == null) {
      setState(() {
        _submitting = false;
        _error = _uploader.error;
      });
      return;
    }
    final success = await widget.controller.create(
      mediaId: _uploaded!.id,
      caption: _caption.text.trim().isEmpty ? null : _caption.text.trim(),
      visibility: _visibility,
    );
    if (!mounted) return;
    if (success) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _submitting = false;
        _error = widget.controller.error;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Tạo khoảnh khắc')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            if (_selection == null)
              AspectRatio(
                aspectRatio: 9 / 12,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: const Center(
                    child: Icon(Icons.auto_awesome, size: 64),
                  ),
                ),
              )
            else
              AspectRatio(
                aspectRatio: 9 / 12,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: _selection!.type == MediaType.image
                      ? FutureBuilder(
                          future: _selection!.file.readAsBytes(),
                          builder: (context, snapshot) => snapshot.hasData
                              ? Image.memory(snapshot.data!, fit: BoxFit.cover)
                              : const Center(
                                  child: CircularProgressIndicator(),
                                ),
                        )
                      : const ColoredBox(
                          color: Colors.black87,
                          child: Center(
                            child: Icon(
                              Icons.play_circle,
                              color: Colors.white,
                              size: 72,
                            ),
                          ),
                        ),
                ),
              ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                OutlinedButton.icon(
                  onPressed: _submitting ? null : () => _pick(MediaType.image),
                  icon: const Icon(Icons.image_outlined),
                  label: const Text('Chọn ảnh'),
                ),
                OutlinedButton.icon(
                  onPressed: _submitting ? null : () => _pick(MediaType.video),
                  icon: const Icon(Icons.video_library_outlined),
                  label: const Text('Chọn video'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _caption,
              maxLength: 500,
              decoration: const InputDecoration(labelText: 'Caption'),
            ),
            DropdownButtonFormField<String>(
              initialValue: _visibility,
              decoration: const InputDecoration(labelText: 'Quyền riêng tư'),
              items: const [
                DropdownMenuItem(value: 'public', child: Text('Công khai')),
                DropdownMenuItem(
                  value: 'followers',
                  child: Text('Người theo dõi'),
                ),
                DropdownMenuItem(value: 'friends', child: Text('Bạn bè')),
                DropdownMenuItem(value: 'private', child: Text('Chỉ mình tôi')),
              ],
              onChanged: _submitting
                  ? null
                  : (value) => setState(() => _visibility = value ?? 'public'),
            ),
            if (_uploader.state == UploadState.uploading) ...[
              LinearProgressIndicator(value: _uploader.progress),
              Text('Đang upload ${(_uploader.progress * 100).round()}%'),
            ],
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: AppSpacing.md),
            FilledButton.icon(
              key: const ValueKey('submit-moment-button'),
              onPressed: _submitting ? null : _submit,
              icon: _submitting
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send_rounded),
              label: Text(
                _uploader.state == UploadState.error
                    ? 'Thử lại'
                    : 'Đăng Moment',
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
