import 'package:flutter/material.dart';

class NetworkMedia extends StatelessWidget {
  const NetworkMedia({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.icon = Icons.image_outlined,
    this.borderRadius,
    this.targetWidth,
    this.targetHeight,
  });

  final String? url;
  final BoxFit fit;
  final IconData icon;
  final BorderRadius? borderRadius;
  final double? targetWidth;
  final double? targetHeight;

  static String optimizedUrl(String raw, {int? width, int? height}) {
    final uri = Uri.tryParse(raw);
    if (uri == null ||
        uri.host != 'res.cloudinary.com' ||
        !uri.path.contains('/image/upload/')) {
      return raw;
    }
    final transforms = <String>['f_auto', 'q_auto', 'c_limit'];
    if (width != null && width > 0) transforms.add('w_$width');
    if (height != null && height > 0) transforms.add('h_$height');
    return raw.replaceFirst(
      '/image/upload/',
      '/image/upload/${transforms.join(',')}/',
    );
  }

  @override
  Widget build(BuildContext context) {
    final normalizedUrl = url?.trim() ?? '';
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    final width = targetWidth == null
        ? null
        : (targetWidth! * pixelRatio).round().clamp(1, 1920);
    final height = targetHeight == null
        ? null
        : (targetHeight! * pixelRatio).round().clamp(1, 1920);
    final displayUrl = optimizedUrl(
      normalizedUrl,
      width: width,
      height: height,
    );
    final child = normalizedUrl.isEmpty
        ? _placeholder(context)
        : Image.network(
            displayUrl,
            fit: fit,
            // Flutter Web normally decodes network bytes through XHR, which
            // requires CORS headers. Third-party demo sources such as
            // i.pravatar.cc do not provide them. This official Flutter
            // strategy retries with an HTML image element on Web while keeping
            // the normal image provider on Android and iOS.
            webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
            frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
              if (wasSynchronouslyLoaded || frame != null) return child;
              return _placeholder(context, isLoading: true);
            },
            errorBuilder: (context, error, stackTrace) => _placeholder(context),
          );

    final radius = borderRadius;
    return radius == null
        ? child
        : ClipRRect(borderRadius: radius, child: child);
  }

  Widget _placeholder(BuildContext context, {bool isLoading = false}) {
    final colors = Theme.of(context).colorScheme;
    return ColoredBox(
      color: colors.surfaceContainerHighest,
      child: Center(
        child: isLoading
            ? SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: colors.primary,
                ),
              )
            : Icon(icon, size: 42, color: colors.outline),
      ),
    );
  }
}
