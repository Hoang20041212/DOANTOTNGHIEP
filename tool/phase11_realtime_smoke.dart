import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

Future<void> main() async {
  final env = Platform.environment;
  final api = env['SMOKE_API_URL'] ?? 'http://127.0.0.1:8000/api/v1';
  final ws = env['SMOKE_WS_URL'] ?? 'ws://127.0.0.1:8080';
  final appKey = _required(env, 'SMOKE_WS_APP_KEY');
  final userA = await _login(
    api,
    env['SMOKE_USER_A'] ?? 'demo@lume.vn',
    env['SMOKE_PASSWORD_A'] ?? 'Lume123!',
  );
  final userB = await _login(
    api,
    _required(env, 'SMOKE_USER_B'),
    env['SMOKE_PASSWORD_B'] ?? 'password',
  );
  final dioA = _authorized(api, userA.token);
  final dioB = _authorized(api, userB.token);
  final created = _data(
    await dioA.post<Object?>(
      '/conversations',
      data: {
        'type': 'direct',
        'member_ids': [userB.id],
      },
    ),
  );
  final conversationId = created['id'].toString();
  final socketA = await _PusherSocket.connect(
    '$ws/app/$appKey?protocol=7&client=lume-smoke&version=1.0&flash=false',
  );
  final socketB = await _PusherSocket.connect(
    '$ws/app/$appKey?protocol=7&client=lume-smoke&version=1.0&flash=false',
  );
  _PusherSocket? reconnectedB;
  try {
    await socketA.subscribe(dioA, conversationId);
    await socketB.subscribe(dioB, conversationId);
    final textLatency = Stopwatch()..start();
    final textEvent = socketB.next('message.sent');
    final text = _data(
      await dioA.post<Object?>(
        '/conversations/$conversationId/messages',
        data: {'type': 'text', 'content': 'Phase 11 realtime smoke'},
      ),
    );
    _expectMessage(await textEvent, text['id'].toString(), 'text realtime');
    textLatency.stop();
    _expectNearInstant(textLatency, 'A -> B text realtime');

    final replyLatency = Stopwatch()..start();
    final replyEvent = socketA.next('message.sent');
    final reply = _data(
      await dioB.post<Object?>(
        '/conversations/$conversationId/messages',
        data: {
          'type': 'text',
          'content': 'Reply smoke',
          'reply_to_message_id': text['id'],
        },
      ),
    );
    final replyPayload = _expectMessage(
      await replyEvent,
      reply['id'].toString(),
      'reply realtime',
    );
    if ((replyPayload['reply_to'] as Map?)?['id']?.toString() !=
        text['id'].toString()) {
      throw StateError('Reply preview mismatch');
    }
    replyLatency.stop();
    _expectNearInstant(replyLatency, 'B -> A reply realtime');

    final reactionEvent = socketB.next('message.reaction.updated');
    await dioA.post<Object?>(
      '/messages/${reply['id']}/reactions',
      data: {'reaction': 'heart'},
    );
    await reactionEvent;

    final readEvent = socketA.next('conversation.read');
    await dioB.post<Object?>(
      '/conversations/$conversationId/read',
      data: {'last_read_message_id': text['id']},
    );
    final read = await readEvent;
    if (read['last_read_message_id']?.toString() != text['id'].toString()) {
      throw StateError('Read cursor mismatch');
    }

    final typingEvent = socketA.next('client-typing.started');
    socketB.clientEvent(conversationId, 'typing.started', {
      'conversation_id': conversationId,
      'user_id': userB.id,
    });
    await typingEvent;

    final media = await _uploadTinyPng(dioA);
    final imageEvent = socketB.next('message.sent');
    final image = _data(
      await dioA.post<Object?>(
        '/conversations/$conversationId/messages',
        data: {'type': 'image', 'media_id': media['id']},
      ),
    );
    final imagePayload = _expectMessage(
      await imageEvent,
      image['id'].toString(),
      'image realtime',
    );
    if ((imagePayload['media'] as Map?)?['url'] == null) {
      throw StateError('Image URL missing');
    }

    final history = _list(
      await dioB.get<Object?>('/conversations/$conversationId/messages'),
    );
    final ids = history.map((item) => (item as Map)['id'].toString()).toSet();
    if (!ids.containsAll([
      text['id'].toString(),
      reply['id'].toString(),
      image['id'].toString(),
    ])) {
      throw StateError('Persistence check failed');
    }

    final momentMedia = await _uploadTinyPng(dioA);
    final moment = _data(
      await dioA.post<Object?>(
        '/moments',
        data: {
          'media_id': momentMedia['id'],
          'caption': 'Moment realtime smoke',
          'visibility': 'public',
        },
      ),
    );
    final momentReplyEvent = socketA.next('message.sent');
    final momentReply = _data(
      await dioB.post<Object?>(
        '/moments/${moment['id']}/reply',
        data: {'content': 'hello moment realtime'},
      ),
    );
    final momentReplyPayload = _expectMessage(
      await momentReplyEvent,
      (momentReply['message'] as Map)['id'].toString(),
      'moment reply realtime',
    );
    if ((momentReplyPayload['moment'] as Map?)?['id']?.toString() !=
        moment['id'].toString()) {
      throw StateError('Moment reply reference mismatch');
    }

    await socketB.close();
    reconnectedB = await _PusherSocket.connect(
      '$ws/app/$appKey?protocol=7&client=lume-smoke&version=1.0&flash=false',
    );
    await reconnectedB.subscribe(dioB, conversationId);
    final reconnectEvent = reconnectedB.next('message.sent');
    final reconnectMessage = _data(
      await dioA.post<Object?>(
        '/conversations/$conversationId/messages',
        data: {'type': 'text', 'content': 'hello after reconnect'},
      ),
    );
    _expectMessage(
      await reconnectEvent,
      reconnectMessage['id'].toString(),
      'reconnect realtime',
    );
    stdout.writeln(
      'PHASE11_SMOKE_OK conversation=$conversationId '
      'text=${text['id']} text_ms=${textLatency.elapsedMilliseconds} '
      'reply=${reply['id']} reply_ms=${replyLatency.elapsedMilliseconds} '
      'image=${image['id']} moment_reply=${(momentReply['message'] as Map)['id']} '
      'reconnect=${reconnectMessage['id']}',
    );
  } finally {
    await socketA.close();
    await socketB.close();
    await reconnectedB?.close();
  }
}

void _expectNearInstant(Stopwatch latency, String label) {
  if (latency.elapsed > const Duration(seconds: 5)) {
    throw StateError('$label was too slow: ${latency.elapsedMilliseconds} ms');
  }
}

String _required(Map<String, String> env, String key) {
  final value = env[key];
  if (value == null || value.isEmpty) throw StateError('$key is required');
  return value;
}

Dio _authorized(String api, String token) => Dio(
  BaseOptions(
    baseUrl: api,
    headers: {'Accept': 'application/json', 'Authorization': 'Bearer $token'},
  ),
);
Future<_Session> _login(String api, String identifier, String password) async {
  try {
    final response =
        await Dio(
          BaseOptions(baseUrl: api, headers: {'Accept': 'application/json'}),
        ).post<Object?>(
          '/auth/login',
          data: {'identifier': identifier.trim(), 'password': password},
        );
    final data = _data(response);
    return _Session(
      data['access_token'].toString(),
      (data['user'] as Map)['id'].toString(),
    );
  } on DioException catch (error) {
    throw StateError(
      'Login failed for ${identifier.trim()}: ${error.response?.data}',
    );
  }
}

Map<String, dynamic> _data(Response<Object?> response) =>
    Map<String, dynamic>.from((response.data as Map)['data'] as Map);
List<dynamic> _list(Response<Object?> response) =>
    List<dynamic>.from((response.data as Map)['data'] as List);
Map<String, dynamic> _expectMessage(
  Map<String, dynamic> event,
  String id,
  String label,
) {
  final message = Map<String, dynamic>.from(event['message'] as Map);
  if (message['id']?.toString() != id) throw StateError('$label ID mismatch');
  return message;
}

Future<Map<String, dynamic>> _uploadTinyPng(Dio dio) async {
  final bytes = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
  );
  final response = await dio.post<Object?>(
    '/media',
    data: FormData.fromMap({
      'type': 'image',
      'file': MultipartFile.fromBytes(
        bytes,
        filename: 'phase11-smoke.png',
        contentType: DioMediaType('image', 'png'),
      ),
    }),
  );
  return _data(response);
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
  void clientEvent(
    String conversationId,
    String event,
    Map<String, dynamic> data,
  ) => channel.sink.add(
    jsonEncode({
      'event': 'client-$event',
      'channel': 'private-conversation.$conversationId',
      'data': jsonEncode(data),
    }),
  );
  Future<void> close() async {
    await channel.sink.close();
    await _events.close();
  }
}
