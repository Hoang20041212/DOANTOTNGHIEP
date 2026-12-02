import 'package:image_picker/image_picker.dart';

import '../../models/media_asset.dart';

typedef UploadProgress = void Function(double progress);

abstract interface class MediaRepository {
  Future<MediaAsset> uploadImage(XFile file, {UploadProgress? onProgress});
  Future<MediaAsset> uploadVideo(XFile file, {UploadProgress? onProgress});
}
