import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../core/repositories/moment_repository.dart';
import '../../data/moments_controller.dart';
import '../../models/media_asset.dart';
import '../../models/moment.dart';
import '../../widgets/user_avatar.dart';

class MomentViewerScreen extends StatefulWidget {
  const MomentViewerScreen({
    super.key,
    required this.moments,
    required this.initialIndex,
    required this.controller,
    required this.currentUserId,
  });
  final List<Moment> moments;
  final int initialIndex;
  final MomentsController controller;
  final String? currentUserId;
  @override
  State<MomentViewerScreen> createState() => _MomentViewerScreenState();
}

class _MomentViewerScreenState extends State<MomentViewerScreen> {
  final _reply = TextEditingController();
  VideoPlayerController? _video;
  Timer? _ticker;
  late int _index;
  double _progress = 0;
  bool _paused = false, _sending = false;
  String? _mediaError;
  Moment get moment => widget.moments[_index];
  bool get isOwner => moment.userId == widget.currentUserId;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, widget.moments.length - 1);
    _prepare();
  }

  Future<void> _prepare() async {
    _ticker?.cancel();
    await _video?.dispose();
    _video = null;
    _progress = 0;
    _paused = false;
    _mediaError = null;
    if (moment.isExpired) {
      if (mounted) _close();
      return;
    }
    unawaited(widget.controller.markViewed(moment.id));
    if (moment.media.type == MediaType.video) {
      final video = VideoPlayerController.networkUrl(
        Uri.parse(moment.media.url),
      );
      _video = video;
      try {
        await video.initialize();
        if (!mounted || !identical(_video, video)) return;
        await video.play();
      } catch (_) {
        if (mounted) setState(() => _mediaError = 'Không thể phát video này.');
      }
    }
    if (!mounted) return;
    setState(() {});
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
  }

  void _tick() {
    if (!mounted || _paused || _mediaError != null) return;
    if (_video case final video?) {
      final duration = video.value.duration.inMilliseconds;
      if (duration <= 0) return;
      _progress = video.value.position.inMilliseconds / duration;
    } else {
      _progress += .02;
    }
    if (_progress >= 1) {
      _next();
    } else {
      setState(() {});
    }
  }

  void _next() {
    if (_index >= widget.moments.length - 1) {
      _close();
      return;
    }
    setState(() => _index++);
    unawaited(_prepare());
  }

  void _close() {
    _ticker?.cancel();
    final navigator = Navigator.of(context, rootNavigator: true);
    if (navigator.canPop()) navigator.pop();
  }

  void _previous() {
    if (_index == 0) {
      setState(() => _progress = 0);
      return;
    }
    setState(() => _index--);
    unawaited(_prepare());
  }

  void _pause(bool value) {
    _paused = value;
    value ? _video?.pause() : _video?.play();
    if (mounted) setState(() {});
  }

  Future<void> _sendReply() async {
    final content = _reply.text.trim();
    if (content.isEmpty || _sending || isOwner) return;
    setState(() => _sending = true);
    try {
      await widget.controller.reply(moment.id, content);
      _reply.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã gửi câu trả lời vào tin nhắn.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _showViewers() async {
    _pause(true);
    List<MomentViewer> viewers = const [];
    Object? error;
    try {
      viewers = await widget.controller.viewers(moment.id);
    } catch (value) {
      error = value;
    }
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: error != null
              ? const Center(child: Text('Không thể tải danh sách người xem.'))
              : viewers.isEmpty
              ? const Center(child: Text('Chưa có ai xem Moment này.'))
              : ListView(
                  children: [
                    const Text(
                      'Đã xem bởi',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    ...viewers.map(
                      (viewer) => ListTile(
                        leading: UserAvatar(
                          imageUrl: viewer.avatarUrl,
                          size: 40,
                        ),
                        title: Text(viewer.name),
                        subtitle: Text(_relative(viewer.viewedAt)),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
    if (mounted) _pause(false);
  }

  Future<void> _ownerAction(String action) async {
    if (action == 'delete') {
      await widget.controller.delete(moment.id);
      if (mounted) _close();
      return;
    }
    if (action.startsWith('privacy:')) {
      await widget.controller.updateVisibility(moment.id, action.substring(8));
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _video?.dispose();
    _reply.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: SafeArea(
      child: Stack(
        fit: StackFit.expand,
        children: [
          _media(),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: _previous,
                  onLongPressStart: (_) => _pause(true),
                  onLongPressEnd: (_) => _pause(false),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: _next,
                  onLongPressStart: (_) => _pause(true),
                  onLongPressEnd: (_) => _pause(false),
                ),
              ),
            ],
          ),
          Positioned(
            top: 8,
            left: 10,
            right: 10,
            child: Column(
              children: [
                Row(
                  children: List.generate(
                    widget.moments.length,
                    (i) => Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: LinearProgressIndicator(
                          value: i < _index
                              ? 1
                              : i == _index
                              ? _progress.clamp(0, 1)
                              : 0,
                          color: Colors.white,
                          backgroundColor: Colors.white30,
                          minHeight: 3,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    UserAvatar(imageUrl: moment.userAvatarUrl, size: 38),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${moment.userName} · ${_relative(moment.createdAt)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (isOwner)
                      PopupMenuButton<String>(
                        iconColor: Colors.white,
                        onSelected: _ownerAction,
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'privacy:public',
                            child: Text('Công khai'),
                          ),
                          PopupMenuItem(
                            value: 'privacy:followers',
                            child: Text('Người theo dõi'),
                          ),
                          PopupMenuItem(
                            value: 'privacy:friends',
                            child: Text('Bạn bè'),
                          ),
                          PopupMenuItem(
                            value: 'privacy:private',
                            child: Text('Chỉ mình tôi'),
                          ),
                          PopupMenuDivider(),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text('Xóa Moment'),
                          ),
                        ],
                      ),
                    IconButton(
                      onPressed: _close,
                      icon: const Icon(Icons.close, color: Colors.white),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (moment.caption.isNotEmpty)
            Positioned(
              left: 20,
              right: 20,
              bottom: isOwner ? 76 : 88,
              child: Text(
                moment.caption,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  shadows: [Shadow(blurRadius: 8)],
                ),
              ),
            ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 10,
            child: isOwner
                ? TextButton.icon(
                    onPressed: _showViewers,
                    icon: const Icon(Icons.visibility, color: Colors.white),
                    label: Text(
                      'Đã xem bởi ${moment.viewCount}',
                      style: const TextStyle(color: Colors.white),
                    ),
                  )
                : Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _reply,
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            hintText: 'Trả lời...',
                            hintStyle: const TextStyle(color: Colors.white70),
                            filled: true,
                            fillColor: Colors.black38,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                          onSubmitted: (_) => _sendReply(),
                        ),
                      ),
                      IconButton(
                        onPressed: _sending ? null : _sendReply,
                        icon: _sending
                            ? const SizedBox.square(
                                dimension: 22,
                                child: CircularProgressIndicator(),
                              )
                            : const Icon(Icons.send, color: Colors.white),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    ),
  );
  Widget _media() {
    if (_mediaError != null) {
      return Center(
        child: Text(_mediaError!, style: const TextStyle(color: Colors.white)),
      );
    }
    if (moment.media.type == MediaType.video) {
      final video = _video;
      if (video == null || !video.value.isInitialized) {
        return const Center(child: CircularProgressIndicator());
      }
      return Center(
        child: AspectRatio(
          aspectRatio: video.value.aspectRatio,
          child: VideoPlayer(video),
        ),
      );
    }
    return Image.network(
      moment.media.url,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => const Center(
        child: Text(
          'Không thể tải ảnh này.',
          style: TextStyle(color: Colors.white),
        ),
      ),
    );
  }

  String _relative(DateTime value) {
    final d = DateTime.now().difference(value);
    if (d.inMinutes < 1) return 'vừa xong';
    if (d.inHours < 1) return '${d.inMinutes} phút trước';
    if (d.inDays < 1) return '${d.inHours} giờ trước';
    return '${d.inDays} ngày trước';
  }
}
