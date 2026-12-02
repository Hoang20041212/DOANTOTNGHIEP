import '../../core/api/api_client.dart';
import '../../core/repositories/moment_repository.dart';
import '../../models/moment.dart';

class MomentRepositoryImpl implements MomentRepository {
  MomentRepositoryImpl(this._client);
  final ApiClient _client;

  @override
  Future<List<Moment>> getMoments() async => (await _client.get<List<Moment>>(
    '/moments',
    decoder: (json) => (json as List)
        .map((item) => Moment.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList(growable: false),
  )).data;

  @override
  Future<Moment> createMoment({
    required String mediaId,
    String? caption,
    required String visibility,
  }) async => (await _client.post<Moment>(
    '/moments',
    data: {'media_id': mediaId, 'caption': caption, 'visibility': visibility},
    decoder: (json) => Moment.fromJson(Map<String, dynamic>.from(json as Map)),
  )).data;

  @override
  Future<void> deleteMoment(String id) => _client.delete('/moments/$id');

  @override
  Future<void> markViewed(String id) async {
    await _client.post<Object?>(
      '/moments/$id/view',
      data: const {},
      decoder: (json) => json,
    );
  }

  @override
  Future<List<MomentViewer>> getViewers(String id) async =>
      (await _client.get<List<MomentViewer>>(
        '/moments/$id/viewers',
        decoder: (json) => (json as List).map((value) {
          final item = Map<String, dynamic>.from(value as Map);
          return MomentViewer(
            id: item['id']?.toString() ?? '',
            name: item['display_name']?.toString() ?? '',
            avatarUrl: item['avatar_url']?.toString() ?? '',
            viewedAt:
                DateTime.tryParse(
                  item['viewed_at']?.toString() ?? '',
                )?.toLocal() ??
                DateTime.now(),
          );
        }).toList(),
      )).data;

  @override
  Future<void> updateVisibility(String id, String visibility) async {
    await _client.patch<Object?>(
      '/moments/$id',
      data: {'visibility': visibility},
      decoder: (json) => json,
    );
  }

  @override
  Future<String> reply(String id, String content) async {
    final response = await _client.post<Map<String, dynamic>>(
      '/moments/$id/reply',
      data: {'content': content},
      decoder: (json) => Map<String, dynamic>.from(json as Map),
    );
    return response.data['conversation_id']?.toString() ?? '';
  }
}
