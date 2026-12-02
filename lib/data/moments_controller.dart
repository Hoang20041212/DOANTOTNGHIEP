import 'package:flutter/foundation.dart';

import '../core/api/api_exception.dart';
import '../core/repositories/moment_repository.dart';
import '../models/moment.dart';

class MomentsController extends ChangeNotifier {
  MomentsController(this._repository);
  final MomentRepository _repository;
  final List<Moment> _moments = [];
  bool _isLoading = false;
  String? _error;

  List<Moment> get moments =>
      List.unmodifiable(_moments.where((m) => !m.isExpired));
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> load() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _moments
        ..clear()
        ..addAll(
          (await _repository.getMoments()).where((item) => !item.isExpired),
        );
    } catch (error) {
      _error = error is ApiException
          ? error.error.message
          : 'Không thể tải Moments';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> create({
    required String mediaId,
    String? caption,
    required String visibility,
  }) async {
    try {
      final moment = await _repository.createMoment(
        mediaId: mediaId,
        caption: caption,
        visibility: visibility,
      );
      _moments.removeWhere((item) => item.id == moment.id);
      _moments.insert(0, moment);
      _error = null;
      notifyListeners();
      return true;
    } catch (error) {
      _error = error is ApiException
          ? error.error.message
          : 'Không thể tạo Moment';
      notifyListeners();
      return false;
    }
  }

  Future<void> markViewed(String id) => _repository.markViewed(id);
  Future<List<MomentViewer>> viewers(String id) => _repository.getViewers(id);
  Future<String> reply(String id, String content) =>
      _repository.reply(id, content);

  Future<bool> updateVisibility(String id, String visibility) async {
    try {
      await _repository.updateVisibility(id, visibility);
      await load();
      return true;
    } catch (error) {
      _error = error is ApiException
          ? error.error.message
          : 'Không thể đổi quyền riêng tư';
      notifyListeners();
      return false;
    }
  }

  Future<void> delete(String id) async {
    try {
      await _repository.deleteMoment(id);
      _moments.removeWhere((item) => item.id == id);
      notifyListeners();
    } catch (error) {
      _error = error is ApiException
          ? error.error.message
          : 'Không thể xóa Moment';
      notifyListeners();
    }
  }
}
