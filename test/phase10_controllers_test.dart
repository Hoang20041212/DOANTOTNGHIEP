import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:social_commerce_app/core/api/api_error.dart';
import 'package:social_commerce_app/core/api/api_exception.dart';
import 'package:social_commerce_app/core/repositories/media_repository.dart';
import 'package:social_commerce_app/core/repositories/moment_repository.dart';
import 'package:social_commerce_app/data/media_upload_controller.dart';
import 'package:social_commerce_app/data/moments_controller.dart';
import 'package:social_commerce_app/models/media_asset.dart';
import 'package:social_commerce_app/models/moment.dart';

void main() {
  group('media upload state', () {
    test('selection, loading, progress and success are observable', () async {
      final repository = _FakeMediaRepository();
      final controller = MediaUploadController(repository);
      addTearDown(controller.dispose);

      controller.selecting();
      expect(controller.state, UploadState.selecting);
      final request = controller.upload(_selection());
      expect(controller.state, UploadState.uploading);
      await Future<void>.delayed(Duration.zero);
      repository.progress?.call(.4);
      expect(controller.progress, .4);
      repository.completer.complete(_asset());
      expect((await request)?.id, 'media-1');
      expect(controller.state, UploadState.success);
      expect(controller.progress, 1);
    });

    test('upload error exposes retryable error state', () async {
      final repository = _FakeMediaRepository()..fail = true;
      final controller = MediaUploadController(repository);
      addTearDown(controller.dispose);
      expect(await controller.upload(_selection()), isNull);
      expect(controller.state, UploadState.error);
      expect(
        controller.error,
        'Không thể tải media lên lúc này. Vui lòng thử lại.',
      );
      expect(controller.error, isNot(contains('cURL')));

      repository.fail = false;
      repository.completer = Completer<MediaAsset>()..complete(_asset());
      expect(await controller.upload(_selection()), isNotNull);
      expect(controller.state, UploadState.success);
    });

    test('upload error exposes the field validation detail', () async {
      final repository = _FakeMediaRepository()
        ..fail = true
        ..failure = const ApiError(
          message: 'Dữ liệu không hợp lệ',
          code: 'VALIDATION_ERROR',
          errors: <String, List<String>>{
            'file': <String>['Ảnh chỉ hỗ trợ JPG, JPEG, PNG hoặc WebP.'],
          },
        );
      final controller = MediaUploadController(repository);
      addTearDown(controller.dispose);

      expect(await controller.upload(_selection()), isNull);
      expect(controller.error, 'Ảnh chỉ hỗ trợ JPG, JPEG, PNG hoặc WebP.');
    });

    test('storage unavailable error remains friendly and retryable', () async {
      final repository = _FakeMediaRepository()
        ..fail = true
        ..failure = const ApiError(
          message: 'Provider detail must not reach UI',
          code: 'MEDIA_STORAGE_UNAVAILABLE',
        )
        ..failureStatus = 503;
      final controller = MediaUploadController(repository);
      addTearDown(controller.dispose);

      expect(await controller.upload(_selection()), isNull);
      expect(
        controller.error,
        'Dịch vụ lưu trữ media tạm thời không khả dụng. Vui lòng thử lại.',
      );
    });
  });

  group('moments API state', () {
    test(
      'loads active moments and filters expired values defensively',
      () async {
        final repository = _FakeMomentRepository();
        final controller = MomentsController(repository);
        addTearDown(controller.dispose);
        await controller.load();
        expect(controller.moments.map((item) => item.id), ['active']);
      },
    );

    test('create inserts immediately and delete removes it', () async {
      final repository = _FakeMomentRepository();
      final controller = MomentsController(repository);
      addTearDown(controller.dispose);
      expect(
        await controller.create(
          mediaId: 'media-1',
          caption: 'Mới',
          visibility: 'public',
        ),
        isTrue,
      );
      expect(controller.moments.first.id, 'created');
      await controller.delete('created');
      expect(controller.moments.where((item) => item.id == 'created'), isEmpty);
      expect(repository.deleted, ['created']);
    });
  });
}

SelectedMedia _selection() => SelectedMedia(
  file: XFile.fromData(
    Uint8List.fromList([0xff, 0xd8, 0xff, 0xe0]),
    name: 'photo.jpg',
    mimeType: 'image/jpeg',
  ),
  type: MediaType.image,
);

MediaAsset _asset() => const MediaAsset(
  id: 'media-1',
  url: 'https://res.cloudinary.com/demo/photo.jpg',
  type: MediaType.image,
);

Moment _moment(String id, {bool expired = false}) => Moment(
  id: id,
  userId: 'user-1',
  userName: 'Lume',
  userAvatarUrl: '',
  media: _asset(),
  createdAt: DateTime.now().subtract(const Duration(minutes: 2)),
  expiresAt: DateTime.now().add(Duration(hours: expired ? -1 : 23)),
  viewCount: 0,
);

class _FakeMediaRepository implements MediaRepository {
  Completer<MediaAsset> completer = Completer<MediaAsset>();
  UploadProgress? progress;
  bool fail = false;
  ApiError failure = const ApiError(
    message: 'cURL error 7: Failed to connect to api.cloudinary.com:443',
    code: 'SERVER_ERROR',
  );
  int? failureStatus = 500;

  @override
  Future<MediaAsset> uploadImage(XFile file, {UploadProgress? onProgress}) {
    if (fail) {
      throw ApiException(error: failure, statusCode: failureStatus);
    }
    progress = onProgress;
    return completer.future;
  }

  @override
  Future<MediaAsset> uploadVideo(XFile file, {UploadProgress? onProgress}) =>
      uploadImage(file, onProgress: onProgress);
}

class _FakeMomentRepository implements MomentRepository {
  final deleted = <String>[];

  @override
  Future<List<Moment>> getMoments() async => [
    _moment('active'),
    _moment('expired', expired: true),
  ];

  @override
  Future<Moment> createMoment({
    required String mediaId,
    String? caption,
    required String visibility,
  }) async => _moment('created');

  @override
  Future<void> deleteMoment(String id) async {
    deleted.add(id);
  }

  @override
  Future<List<MomentViewer>> getViewers(String id) async => const [];

  @override
  Future<void> markViewed(String id) async {}

  @override
  Future<String> reply(String id, String content) async => 'conversation-1';

  @override
  Future<void> updateVisibility(String id, String visibility) async {}
}
