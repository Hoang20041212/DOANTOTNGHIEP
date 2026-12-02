import 'package:image_picker/image_picker.dart';

enum MediaType { image, video }

class MediaAsset {
  const MediaAsset({
    required this.id,
    required this.url,
    required this.type,
    this.thumbnailUrl,
    this.width,
    this.height,
    this.duration,
  });

  final String id;
  final String url;
  final String? thumbnailUrl;
  final MediaType type;
  final int? width;
  final int? height;
  final double? duration;

  factory MediaAsset.fromJson(Map<String, dynamic> json) => MediaAsset(
    id: json['id']?.toString() ?? '',
    url: json['url']?.toString() ?? '',
    thumbnailUrl: json['thumbnail_url']?.toString(),
    type: json['type'] == 'video' ? MediaType.video : MediaType.image,
    width: _integer(json['width']),
    height: _integer(json['height']),
    duration: json['duration'] == null
        ? null
        : double.tryParse(json['duration'].toString()),
  );

  static int? _integer(Object? value) =>
      value == null ? null : int.tryParse(value.toString());
}

class SelectedMedia {
  const SelectedMedia({required this.file, required this.type});
  final XFile file;
  final MediaType type;
}
