import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

Future<void> main() async {
  final env = Platform.environment;
  final api = env['SMOKE_API_URL'] ?? 'http://127.0.0.1:8002/api/v1';
  final ws = env['SMOKE_WS_URL'] ?? 'ws://127.0.0.1:8080';
  final key = env['SMOKE_WS_APP_KEY'];
  if (key == null || key.isEmpty) {
    throw StateError('SMOKE_WS_APP_KEY is required');
  }
  final stamp = DateTime.now().microsecondsSinceEpoch;
  final sessions = <_Session>[];
  for (var index = 0; index < 5; index++) {
    sessions.add(await _register(api, stamp, index));
  }
  final a = sessions[0];
  final b = sessions[1];
  final c = sessions[2];
  final d = sessions[3];
  final e = sessions[4];
  final dioA = _authorized(api, a.token);
  final dioB = _authorized(api, b.token);
  final dioC = _authorized(api, c.token);
  final dioD = _authorized(api, d.token);
  final created = _data(
    await dioA.post<Object?>(
      '/conversations/groups',
      data: {
        'name': 'Phase 11.5 Smoke',
        'member_ids': [b.id, c.id],
      },
    ),
  );
  final id = created['id'].toString();
  if (created['member_count'] != 3 || created['current_user_role'] != 'owner') {
    throw StateError('Group creation contract mismatch');
  }

  final socketA = await _PusherSocket.connect(
    '$ws/app/$key?protocol=7&client=lume-group-smoke&version=1.0&flash=false',
  );
  final socketB = await _PusherSocket.connect(
    '$ws/app/$key?protocol=7&client=lume-group-smoke&version=1.0&flash=false',
  );
  final socketC = await _PusherSocket.connect(
    '$ws/app/$key?protocol=7&client=lume-group-smoke&version=1.0&flash=false',
  );
  try {
    await Future.wait([
      socketA.subscribe(dioA, id),
      socketB.subscribe(dioB, id),
      socketC.subscribe(dioC, id),
    ]);
    final eventB = socketB.next('message.sent');
    final eventC = socketC.next('message.sent');
    final message = _data(
      await dioA.post<Object?>(
        '/conversations/$id/messages',
        data: {'type': 'text', 'content': 'Three-user realtime'},
      ),
    );
    await Future.wait([
      _expectMessage(eventB, message['id'].toString()),
      _expectMessage(eventC, message['id'].toString()),
    ]);

    final updateB = socketB.next('conversation.updated');
    await dioA.post<Object?>(
      '/conversations/$id/members',
      data: {
        'user_ids': [d.id],
      },
    );
    await updateB;
    final dInbox = _list(await dioD.get<Object?>('/conversations'));
    if (!dInbox.any((item) => (item as Map)['id'].toString() == id)) {
      throw StateError('Added member cannot see group');
    }
    await dioD.post<Object?>(
      '/conversations/$id/messages',
      data: {'type': 'text', 'content': 'D joined'},
    );

    await dioA.post<Object?>('/conversations/$id/admins/${b.id}');
    await dioB.post<Object?>(
      '/conversations/$id/members',
      data: {
        'user_ids': [e.id],
      },
    );
    try {
      await dioC.post<Object?>(
        '/conversations/$id/members',
        data: {
          'user_ids': [e.id],
        },
      );
      throw StateError('Ordinary member unexpectedly managed group');
    } on DioException catch (error) {
      if (error.response?.statusCode != 403) rethrow;
    }

    final leaveUpdate = socketA.next('conversation.updated');
    await dioC.post<Object?>('/conversations/$id/leave');
    await leaveUpdate;
    try {
      await dioC.get<Object?>('/conversations/$id/messages');
      throw StateError('Former member retained access');
    } on DioException catch (error) {
      if (error.response?.statusCode != 403) rethrow;
    }

    final history = _list(
      await dioB.get<Object?>('/conversations/$id/messages'),
    );
    if (!history.any(
      (item) => (item as Map)['id'].toString() == message['id'].toString(),
    )) {
      throw StateError('Persisted group message missing');
    }
    final systemCount = history
        .where((item) => (item as Map)['type'] == 'system')
        .length;
    if (systemCount < 5) throw StateError('Persisted system messages missing');
    stdout.writeln(
      'PHASE11_5_GROUP_SMOKE_OK conversation=$id users=5 system_messages=$systemCount',
    );
  } finally {
    await Future.wait([socketA.close(), socketB.close(), socketC.close()]);
  }
}

Future<_Session> _register(String api, int stamp, int index) async {
  final response =
      await Dio(
        BaseOptions(baseUrl: api, headers: {'Accept': 'application/json'}),
      ).post<Object?>(
        '/auth/register',
        data: {
          'display_name': 'Group Smoke $index',
          'username': 'group.smoke.$stamp.$index',
          'email': 'group.smoke.$stamp.$index@lume.test',
          'password': 'Strong123!',
          'password_confirmation': 'Strong123!',
        },
      );
  final data = _data(response);
  return _Session(
    data['access_token'].toString(),
    (data['user'] as Map)['id'].toString(),
  );
}

Dio _authorized(String api, String token) => Dio(
  BaseOptions(
    baseUrl: api,
    headers: {'Accept': 'application/json', 'Authorization': 'Bearer $token'},
  ),
);
Map<String, dynamic> _data(Response<Object?> response) =>
    Map<String, dynamic>.from((response.data as Map)['data'] as Map);
List<dynamic> _list(Response<Object?> response) =>
    List<dynamic>.from((response.data as Map)['data'] as List);

Future<void> _expectMessage(
  Future<Map<String, dynamic>> future,
  String id,
) async {
  final event = await future;
  if ((event['message'] as Map)['id'].toString() != id) {
    throw StateError('Realtime message ID mismatch');
  }
}

class _Session {
  const _Session(this.token, this.id);
  final String token;
  final String id;
}

class _PusherSocket {
  _PusherSocket(this.channel, this.socketId, Stream<Object?> frames) {
    frames.listen(_onFrame, onError: _events.addError, onDone: _events.close);
  }
  final WebSocketChannel channel;
  final String socketId;
  final _events = StreamController<Map<String, dynamic>>.broadcast();

  static Future<_PusherSocket> connect(String url) async {
    final channel = WebSocketChannel.connect(Uri.parse(url));
    await channel.ready;
    final frames = channel.stream.asBroadcastStream();
    final first =
        jsonDecode(
              await frames.first.timeout(const Duration(seconds: 10)) as String,
            )
            as Map<String, dynamic>;
    final data = jsonDecode(first['data'] as String) as Map<String, dynamic>;
    return _PusherSocket(channel, data['socket_id'].toString(), frames);
  }

  void _onFrame(Object? frame) {
    if (frame is! String) return;
    final envelope = jsonDecode(frame) as Map<String, dynamic>;
    final event = envelope['event']?.toString();
    if (event == 'pusher:ping') {
      channel.sink.add(jsonEncode({'event': 'pusher:pong', 'data': {}}));
      return;
    }
    final raw = envelope['data'];
    final decoded = raw is String ? jsonDecode(raw) : raw;
    _events.add({
      '_event': event,
      if (decoded is Map) ...Map<String, dynamic>.from(decoded),
    });
  }

  Future<void> subscribe(Dio dio, String conversationId) async {
    final name = 'private-conversation.$conversationId';
    final auth = await dio.post<Object?>(
      '/broadcasting/auth',
      data: {'socket_id': socketId, 'channel_name': name},
    );
    final subscribed = next('pusher_internal:subscription_succeeded');
    channel.sink.add(
      jsonEncode({
        'event': 'pusher:subscribe',
        'data': {'auth': (auth.data as Map)['auth'], 'channel': name},
      }),
    );
    await subscribed;
  }

  Future<Map<String, dynamic>> next(String event) => _events.stream
      .firstWhere((item) => item['_event'] == event)
      .timeout(const Duration(seconds: 15));
  Future<void> close() async {
    await channel.sink.close();
    await _events.close();
  }
}
