import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/repositories/media_repository.dart';
import '../../data/media_upload_controller.dart';
import '../../data/profile_controller.dart';
import '../../models/user_profile.dart';
import '../../models/media_asset.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/network_media.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({
    super.key,
    required this.controller,
    required this.profile,
    this.mediaRepository,
  });

  final ProfileController controller;
  final UserProfile profile;
  final MediaRepository? mediaRepository;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  static const _avatarOptions = [
    'https://i.pravatar.cc/240?img=47',
    'https://i.pravatar.cc/240?img=48',
    'https://i.pravatar.cc/240?img=49',
  ];
  static const _coverOptions = [
    'https://images.unsplash.com/photo-1500530855697-b586d89ba3ee?auto=format&fit=crop&w=1200&q=85',
    'https://images.unsplash.com/photo-1494438639946-1ebd1d20bf85?auto=format&fit=crop&w=1200&q=85',
    'https://images.unsplash.com/photo-1499209974431-9dddcece7f88?auto=format&fit=crop&w=1200&q=85',
  ];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _username;
  late final TextEditingController _bio;
  late final TextEditingController _website;
  late final TextEditingController _location;
  late String _avatarUrl;
  late String _coverUrl;
  bool _saving = false;
  String? _avatarMediaId;
  String? _coverMediaId;
  late final MediaUploadController? _uploader;

  @override
  void initState() {
    super.initState();
    final profile = widget.profile;
    _name = TextEditingController(text: profile.displayName);
    _username = TextEditingController(text: profile.username);
    _bio = TextEditingController(text: profile.bio)..addListener(_refresh);
    _website = TextEditingController(text: profile.website);
    _location = TextEditingController(text: profile.location);
    _avatarUrl = profile.avatarUrl;
    _coverUrl = profile.coverUrl;
    final repository = widget.mediaRepository;
    _uploader = repository == null ? null : MediaUploadController(repository);
    _uploader?.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _bio.removeListener(_refresh);
    _name.dispose();
    _username.dispose();
    _bio.dispose();
    _website.dispose();
    _location.dispose();
    _uploader?.removeListener(_refresh);
    _uploader?.dispose();
    super.dispose();
  }

  Future<void> _chooseImage({required bool avatar}) async {
    if (widget.mediaRepository != null) {
      final source = await showModalBottomSheet<ImageSource>(
        context: context,
        builder: (context) => SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Chọn từ thiết bị'),
                onTap: () => Navigator.pop(context, ImageSource.gallery),
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Chụp ảnh'),
                onTap: () => Navigator.pop(context, ImageSource.camera),
              ),
            ],
          ),
        ),
      );
      if (source == null || !mounted) return;
      final uploader = _uploader!;
      uploader.selecting();
      final file = await ImagePicker().pickImage(
        source: source,
        imageQuality: 92,
        maxWidth: avatar ? 1600 : 2400,
      );
      if (file == null) {
        uploader.idle();
        return;
      }
      final uploaded = await uploader.upload(
        SelectedMedia(file: file, type: MediaType.image),
      );
      if (!mounted || uploaded == null) return;
      setState(() {
        if (avatar) {
          _avatarUrl = uploaded.url;
          _avatarMediaId = uploaded.id;
        } else {
          _coverUrl = uploaded.url;
          _coverMediaId = uploaded.id;
        }
      });
      return;
    }

    final options = avatar ? _avatarOptions : _coverOptions;
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                avatar ? 'Chọn ảnh đại diện mẫu' : 'Chọn ảnh bìa mẫu',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: List.generate(options.length, (index) {
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: index == options.length - 1 ? 0 : AppSpacing.sm,
                      ),
                      child: InkWell(
                        key: ValueKey(
                          '${avatar ? 'avatar' : 'cover'}-option-$index',
                        ),
                        onTap: () {
                          setState(() {
                            if (avatar) {
                              _avatarUrl = options[index];
                            } else {
                              _coverUrl = options[index];
                            }
                          });
                          Navigator.pop(sheetContext);
                        },
                        borderRadius: BorderRadius.circular(AppRadius.large),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadius.large),
                          child: AspectRatio(
                            aspectRatio: avatar ? 1 : 4 / 3,
                            child: NetworkMedia(url: options[index]),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    await Future<void>.delayed(const Duration(milliseconds: 160));
    if (!mounted) return;
    final success = await widget.controller.updateCurrentProfile(
      displayName: _name.text.trim(),
      username: _username.text.trim(),
      bio: _bio.text.trim(),
      location: _location.text.trim(),
      website: _website.text.trim(),
      avatarUrl: _avatarUrl,
      coverUrl: _coverUrl,
      avatarMediaId: _avatarMediaId,
      coverMediaId: _coverMediaId,
    );
    if (!mounted) return;
    if (success) {
      Navigator.of(context).pop();
    } else {
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(widget.controller.error ?? 'Không thể cập nhật hồ sơ'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const ValueKey('edit-profile-screen'),
      appBar: AppBar(
        title: const Text('Chỉnh sửa trang cá nhân'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.md),
            child: FilledButton(
              key: const ValueKey('save-profile-button'),
              onPressed: _saving ? null : _save,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 160),
                child: _saving
                    ? const SizedBox.square(
                        key: ValueKey('saving'),
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Lưu thay đổi', key: ValueKey('save-label')),
              ),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.extraLarge),
                  child: SizedBox(
                    height: 170,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        NetworkMedia(url: _coverUrl),
                        Positioned(
                          right: AppSpacing.sm,
                          bottom: AppSpacing.sm,
                          child: FilledButton.tonalIcon(
                            key: const ValueKey('change-cover-button'),
                            onPressed: () => _chooseImage(avatar: false),
                            icon: const Icon(Icons.wallpaper_rounded),
                            label: const Text('Đổi ảnh bìa'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    ClipOval(
                      child: SizedBox.square(
                        dimension: 86,
                        child: NetworkMedia(url: _avatarUrl),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    OutlinedButton.icon(
                      key: const ValueKey('change-avatar-button'),
                      onPressed: () => _chooseImage(avatar: true),
                      icon: const Icon(Icons.photo_camera_outlined),
                      label: const Text('Đổi ảnh đại diện'),
                    ),
                  ],
                ),
                if (_uploader?.state == UploadState.uploading) ...[
                  const SizedBox(height: AppSpacing.md),
                  LinearProgressIndicator(value: _uploader?.progress),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Đang upload ${((_uploader?.progress ?? 0) * 100).round()}%',
                  ),
                ],
                if (_uploader?.state == UploadState.error) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    _uploader?.error ?? 'Không thể upload ảnh',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                TextFormField(
                  key: const ValueKey('edit-profile-name'),
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Tên hiển thị'),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Tên hiển thị không được để trống'
                      : null,
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  key: const ValueKey('edit-profile-username'),
                  controller: _username,
                  decoration: const InputDecoration(labelText: 'Username'),
                  validator: (value) {
                    final username = value?.trim() ?? '';
                    if (username.isEmpty) return 'Username không được để trống';
                    if (username.contains(RegExp(r'\s'))) {
                      return 'Username không được chứa khoảng trắng';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  key: const ValueKey('edit-profile-bio'),
                  controller: _bio,
                  maxLength: 150,
                  maxLines: 4,
                  decoration: const InputDecoration(labelText: 'Bio'),
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  key: const ValueKey('edit-profile-location'),
                  controller: _location,
                  decoration: const InputDecoration(labelText: 'Địa điểm'),
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  key: const ValueKey('edit-profile-website'),
                  controller: _website,
                  decoration: const InputDecoration(labelText: 'Website'),
                ),
                const SizedBox(height: AppSpacing.xxl),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
