import '../../models/moment.dart';

abstract interface class MomentRepository {
  Future<List<Moment>> getMoments();
  Future<Moment> createMoment({
    required String mediaId,
    String? caption,
    required String visibility,
  });
  Future<void> deleteMoment(String id);
  Future<void> markViewed(String id);
  Future<List<MomentViewer>> getViewers(String id);
  Future<void> updateVisibility(String id, String visibility);
  Future<String> reply(String id, String content);
}

class MomentViewer {
  const MomentViewer({
    required this.id,
    required this.name,
    required this.avatarUrl,
    required this.viewedAt,
  });
  final String id;
  final String name;
  final String avatarUrl;
  final DateTime viewedAt;
}
