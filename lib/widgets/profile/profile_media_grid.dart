import 'package:flutter/material.dart';

import '../../models/user_profile.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../utils/social_count_formatter.dart';
import '../network_media.dart';

class ProfileMediaGrid extends StatelessWidget {
  const ProfileMediaGrid({super.key, required this.items});

  final List<ProfileMedia> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const _MediaEmpty();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900 ? 4 : 3;
        return GridView.builder(
          key: const ValueKey('profile-media-grid'),
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: AppSpacing.sm,
            mainAxisSpacing: AppSpacing.sm,
          ),
          itemBuilder: (context, index) => _MediaTile(item: items[index]),
        );
      },
    );
  }
}

class _MediaTile extends StatefulWidget {
  const _MediaTile({required this.item});
  final ProfileMedia item;

  @override
  State<_MediaTile> createState() => _MediaTileState();
}

class _MediaTileState extends State<_MediaTile> {
  bool hovered = false;

  void _preview() {
    final preview = _MediaPreview(item: widget.item);
    if (MediaQuery.sizeOf(context).width >= 900) {
      showDialog<void>(
        context: context,
        builder: (_) => Dialog(child: preview),
      );
    } else {
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => SafeArea(child: preview),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => hovered = true),
      onExit: (_) => setState(() => hovered = false),
      child: InkWell(
        key: ValueKey('profile-media-${widget.item.id}'),
        onTap: _preview,
        borderRadius: BorderRadius.circular(AppRadius.large),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.large),
          child: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedScale(
                duration: const Duration(milliseconds: 200),
                scale: hovered ? 1.04 : 1,
                child: NetworkMedia(url: widget.item.url),
              ),
              if (widget.item.isVideo)
                const Center(
                  child: CircleAvatar(
                    backgroundColor: Color(0x99000000),
                    child: Icon(Icons.play_arrow_rounded, color: Colors.white),
                  ),
                ),
              AnimatedOpacity(
                opacity: hovered ? 1 : 0,
                duration: const Duration(milliseconds: 160),
                child: ColoredBox(
                  color: Colors.black.withValues(alpha: .38),
                  child: Center(
                    child: Wrap(
                      spacing: AppSpacing.md,
                      children: [
                        _Count(
                          icon: Icons.favorite_rounded,
                          value: widget.item.likeCount,
                        ),
                        _Count(
                          icon: Icons.visibility_rounded,
                          value: widget.item.viewCount,
                        ),
                      ],
                    ),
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

class _Count extends StatelessWidget {
  const _Count({required this.icon, required this.value});
  final IconData icon;
  final int value;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, color: Colors.white, size: 18),
      const SizedBox(width: AppSpacing.xs),
      Text(
        formatSocialCount(value),
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
    ],
  );
}

class _MediaPreview extends StatelessWidget {
  const _MediaPreview({required this.item});
  final ProfileMedia item;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      key: const ValueKey('profile-media-preview'),
      constraints: const BoxConstraints(maxWidth: 760, maxHeight: 760),
      child: AspectRatio(
        aspectRatio: 1,
        child: Stack(
          fit: StackFit.expand,
          children: [
            NetworkMedia(url: item.url),
            if (item.isVideo)
              const Center(
                child: Icon(
                  Icons.play_circle_fill_rounded,
                  size: 72,
                  color: Colors.white,
                ),
              ),
            Positioned(
              top: AppSpacing.sm,
              right: AppSpacing.sm,
              child: IconButton.filledTonal(
                tooltip: 'Đóng',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MediaEmpty extends StatelessWidget {
  const _MediaEmpty();
  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(AppSpacing.xxl),
    child: Center(child: Text('Chưa có ảnh hoặc video')),
  );
}
