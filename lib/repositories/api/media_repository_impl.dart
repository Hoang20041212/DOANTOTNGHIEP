import 'package:image_picker/image_picker.dart';
import 'package:flutter/foundation.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_error.dart';
import '../../core/api/api_exception.dart';
import '../../core/repositories/media_repository.dart';
import '../../models/media_asset.dart';

class MediaRepositoryImpl implements MediaRepository {
  MediaRepositoryImpl(this._client);
  final ApiClient _client;

  @override
  Future<MediaAsset> uploadImage(XFile file, {UploadProgress? onProgress}) =>
      _upload(file, MediaType.image, onProgress);

  @override
  Future<MediaAsset> uploadVideo(XFile file, {UploadProgress? onProgress}) =>
      _upload(file, MediaType.video, onProgress);

  Future<MediaAsset> _upload(
    XFile file,
    MediaType type,
    UploadProgress? onProgress,
  ) async {
    await _validate(file, type);
    void progress(int sent, int total) {
      if (total > 0) onProgress?.call(sent / total);
    }

    MediaAsset decode(Object? json) =>
        MediaAsset.fromJson(Map<String, dynamic>.from(json as Map));
    final response = kIsWeb
        ? await _client.upload<MediaAsset>(
            '/media',
            bytes: await file.readAsBytes(),
            filename: file.name,
            mediaType: file.mimeType,
            fields: {'type': type.name},
            onSendProgress: progress,
            decoder: decode,
          )
        : await _client.uploadPath<MediaAsset>(
            '/media',
            filePath: file.path,
            filename: file.name,
            mediaType: file.mimeType,
            fields: {'type': type.name},
            onSendProgress: progress,
            decoder: decode,
          );
    return response.data;
  }

  Future<void> _validate(XFile file, MediaType type) async {
    final length = await file.length();
    final limit = type == MediaType.image
        ? 10 * 1024 * 1024
        : 500 * 1024 * 1024;
    if (length > limit) {
      throw ApiException(
        error: ApiError(
          message: type == MediaType.image
              ? 'Ảnh không được lớn hơn 10 MB.'
              : 'Video không được lớn hơn 500 MB.',
          code: 'VALIDATION_ERROR',
        ),
      );
    }
    final header = <int>[];
    await for (final chunk in file.openRead(0, length.clamp(0, 32))) {
      header.addAll(chunk);
    }
    bool starts(List<int> value) =>
        header.length >= value.length &&
        List.generate(
          value.length,
          (i) => header[i] == value[i],
        ).every((x) => x);
    final image =
        starts(const [0xff, 0xd8, 0xff]) ||
        starts(const [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]) ||
        (header.length >= 12 &&
            String.fromCharCodes(header.take(4)) == 'RIFF' &&
            String.fromCharCodes(header.skip(8).take(4)) == 'WEBP');
    final video =
        (header.length >= 12 &&
            String.fromCharCodes(header.skip(4).take(4)) == 'ftyp') ||
        starts(const [0x1a, 0x45, 0xdf, 0xa3]);
    if ((type == MediaType.image && !image) ||
        (type == MediaType.video && !video)) {
      throw ApiException(
        error: ApiError(
          message: type == MediaType.image
              ? 'Tệp không phải ảnh JPG, PNG hoặc WebP hợp lệ.'
              : 'Video chỉ hỗ trợ MP4, MOV hoặc WebM hợp lệ.',
          code: 'VALIDATION_ERROR',
        ),
      );
    }
  }
}
