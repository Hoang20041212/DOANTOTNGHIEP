import 'package:flutter/foundation.dart';

import '../core/api/api_exception.dart';
import '../core/repositories/media_repository.dart';
import '../models/media_asset.dart';

enum UploadState { idle, selecting, uploading, success, error }

class MediaUploadController extends ChangeNotifier {
  MediaUploadController(this._repository);
  final MediaRepository _repository;

  UploadState _state = UploadState.idle;
  double _progress = 0;
  String? _error;

  UploadState get state => _state;
  double get progress => _progress;
  String? get error => _error;

  void selecting() {
    _state = UploadState.selecting;
    _error = null;
    notifyListeners();
  }

  void idle() {
    _state = UploadState.idle;
    notifyListeners();
  }

  Future<MediaAsset?> upload(SelectedMedia selection) async {
    _state = UploadState.uploading;
    _progress = 0;
    _error = null;
    notifyListeners();
    final validationError = await _validate(selection);
    if (validationError != null) {
      _state = UploadState.error;
      _progress = 0;
      _error = validationError;
      notifyListeners();
      return null;
    }
    try {
      final result = selection.type == MediaType.image
          ? await _repository.uploadImage(selection.file, onProgress: _update)
          : await _repository.uploadVideo(selection.file, onProgress: _update);
      _progress = 1;
      _state = UploadState.success;
      notifyListeners();
      return result;
    } catch (error, stackTrace) {
      debugPrint('Media upload failed: $error\n$stackTrace');
      _state = UploadState.error;
      _error = error is ApiException
          ? _friendlyApiMessage(error)
          : 'Không thể tải media lên lúc này. Vui lòng thử lại.';
      notifyListeners();
      return null;
    }
  }

  Future<String?> _validate(SelectedMedia selection) async {
    const imageLimit = 10 * 1024 * 1024;
    const videoLimit = 500 * 1024 * 1024;
    final length = await selection.file.length();
    if (selection.type == MediaType.image && length > imageLimit) {
      return 'Ảnh không được lớn hơn 10 MB.';
    }
    if (selection.type == MediaType.video && length > videoLimit) {
      return 'Video không được lớn hơn 500 MB.';
    }

    final header = <int>[];
    await for (final chunk in selection.file.openRead(0, length.clamp(0, 32))) {
      header.addAll(chunk);
      if (header.length >= 32) break;
    }
    bool starts(List<int> signature) =>
        header.length >= signature.length &&
        List.generate(
          signature.length,
          (i) => header[i] == signature[i],
        ).every((match) => match);
    final isJpeg = starts(const [0xff, 0xd8, 0xff]);
    final isPng = starts(const [
      0x89,
      0x50,
      0x4e,
      0x47,
      0x0d,
      0x0a,
      0x1a,
      0x0a,
    ]);
    final isWebp =
        header.length >= 12 &&
        String.fromCharCodes(header.take(4)) == 'RIFF' &&
        String.fromCharCodes(header.skip(8).take(4)) == 'WEBP';
    final isIsoVideo =
        header.length >= 12 &&
        String.fromCharCodes(header.skip(4).take(4)) == 'ftyp';
    final isWebm = starts(const [0x1a, 0x45, 0xdf, 0xa3]);
    if (selection.type == MediaType.image && !(isJpeg || isPng || isWebp)) {
      return 'Tệp không phải ảnh JPG, PNG hoặc WebP hợp lệ.';
    }
    if (selection.type == MediaType.video && !(isIsoVideo || isWebm)) {
      return 'Video chỉ hỗ trợ MP4, MOV hoặc WebM hợp lệ.';
    }
    return null;
  }

  String _friendlyApiMessage(ApiException exception) {
    if (exception.error.code == 'VALIDATION_ERROR') {
      return exception.error.displayMessage;
    }

    return switch (exception.error.code) {
      'MEDIA_STORAGE_UNAVAILABLE' =>
        'Dịch vụ lưu trữ media tạm thời không khả dụng. Vui lòng thử lại.',
      'MEDIA_FILE_REJECTED' =>
        'Dịch vụ lưu trữ không chấp nhận tệp này. Vui lòng chọn tệp khác.',
      'MEDIA_FILE_INVALID' => 'Không thể đọc tệp media. Vui lòng chọn lại tệp.',
      'MEDIA_STORAGE_ERROR' =>
        'Không thể lưu media lúc này. Vui lòng thử lại sau.',
      _
          when (exception.statusCode ?? 0) >= 500 ||
              exception.error.code == 'SERVER_ERROR' =>
        'Không thể tải media lên lúc này. Vui lòng thử lại.',
      _ => exception.error.displayMessage,
    };
  }

  void _update(double value) {
    _progress = value.clamp(0, 1);
    notifyListeners();
  }
}
