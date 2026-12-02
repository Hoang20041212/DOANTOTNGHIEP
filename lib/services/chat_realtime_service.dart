import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../core/api/api_client.dart';
import '../core/config/api_config.dart';

enum ChatConnectionState {
  disconnected,
  connecting,
  connected,
  reconnecting,
  failed,
}

class ChatRealtimeEvent {
  const ChatRealtimeEvent(this.name, this.data);
  final String name;
  final Map<String, dynamic> data;
}

class ChatRealtimeService {
  ChatRealtimeService(this._client);
  final ApiClient _client;
  final StreamController<ChatRealtimeEvent> _events =
      StreamController.broadcast();
  final StreamController<ChatConnectionState> _states =
      StreamController.broadcast();
  final Set<String> _wantedConversations = {};
  String? _wantedUserId;
  final Set<String> _subscribedChannels = {};
  final Set<String> _pendingChannels = {};
  WebSocketChannel? _channel;
  StreamSubscription<Object?>? _subscription;
  Timer? _reconnectTimer;
  Timer? _activityTimer;
  Timer? _pongTimer;
  String? _socketId;
  Duration _activityTimeout = const Duration(seconds: 30);
  bool _closed = false;
  bool _handlingLoss = false;
  int _attempt = 0;
  ChatConnectionState state = ChatConnectionState.disconnected;
  String? lastError;

  Stream<ChatRealtimeEvent> get events => _events.stream;
  Stream<ChatConnectionState> get states => _states.stream;
  Set<String> get wantedConversationIds =>
      Set.unmodifiable(_wantedConversations);
  Set<String> get subscribedConversationIds => _subscribedChannels
      .where((channel) => channel.startsWith('private-conversation.'))
      .map((channel) => channel.substring('private-conversation.'.length))
      .toSet();

  Future<void> connect() async {
    if (_closed ||
        state == ChatConnectionState.connecting ||
        state == ChatConnectionState.connected) {
      return;
    }
    _setState(
      _attempt == 0
          ? ChatConnectionState.connecting
          : ChatConnectionState.reconnecting,
    );
    final uri = Uri(
      scheme: ApiConfig.wsScheme,
      host: ApiConfig.wsHost,
      port: ApiConfig.wsPort,
      path: '/app/${ApiConfig.wsAppKey}',
      queryParameters: const {
        'protocol': '7',
        'client': 'lume-flutter',
        'version': '1.0',
        'flash': 'false',
      },
    );
    _debug('connecting ${uri.scheme}://${uri.host}:${uri.port}${uri.path}');
    _handlingLoss = false;
    try {
      final channel = WebSocketChannel.connect(uri);
      await channel.ready.timeout(const Duration(seconds: 10));
      _channel = channel;
      _subscription = channel.stream.listen(
        _onFrame,
        onError: (error) => _lost('WebSocket error: $error'),
        onDone: () => _lost('WebSocket closed'),
        cancelOnError: true,
      );
    } catch (error) {
      _lost('Connect failed: $error');
    }
  }

  Future<void> subscribe(String conversationId) async {
    _wantedConversations.add(conversationId);
    if (_socketId != null) {
      await _subscribePrivate('private-conversation.$conversationId');
    }
  }

  Future<void> subscribeAll(Iterable<String> conversationIds) async {
    _wantedConversations.addAll(conversationIds);
    if (_socketId == null) return;
    await Future.wait(
      conversationIds.map(
        (id) => _subscribePrivate('private-conversation.$id'),
      ),
    );
  }

  Future<void> subscribeUser(String userId) async {
    _wantedUserId = userId;
    if (_socketId != null) await _subscribePrivate('private-user.$userId');
  }

  void unsubscribeUser(String userId) {
    if (_wantedUserId == userId) _wantedUserId = null;
    final name = 'private-user.$userId';
    if (_subscribedChannels.remove(name)) {
      _send('pusher:unsubscribe', {'channel': name});
    }
    _pendingChannels.remove(name);
  }

  void unsubscribe(String conversationId) {
    _wantedConversations.remove(conversationId);
    final name = 'private-conversation.$conversationId';
    if (_subscribedChannels.remove(name)) {
      _send('pusher:unsubscribe', {'channel': name});
    }
    _pendingChannels.remove(name);
  }

  void sendTyping(
    String conversationId, {
    required bool started,
    String? userId,
    String? displayName,
  }) {
    final channel = 'private-conversation.$conversationId';
    if (!_subscribedChannels.contains(channel)) return;
    _send(
      'client-typing.${started ? 'started' : 'stopped'}',
      {
        'conversation_id': conversationId,
        'user_id': ?userId,
        'display_name': ?displayName,
      },
      channel: channel,
      encodeData: true,
    );
  }

  Future<void> _subscribePrivate(String channelName) async {
    if (_subscribedChannels.contains(channelName) ||
        _pendingChannels.contains(channelName) ||
        _socketId == null) {
      return;
    }
    _pendingChannels.add(channelName);
    _debug('authorizing $channelName');
    try {
      final auth = await _client.postRawMap(
        '/broadcasting/auth',
        data: {'socket_id': _socketId, 'channel_name': channelName},
      );
      _send('pusher:subscribe', {
        'auth': auth['auth'],
        if (auth['channel_data'] != null) 'channel_data': auth['channel_data'],
        'channel': channelName,
      });
    } catch (error) {
      _pendingChannels.remove(channelName);
      lastError = 'Channel authorization failed for $channelName: $error';
      _debug(lastError!);
      _events.add(
        ChatRealtimeEvent('realtime.subscription_failed', {
          'channel': channelName,
          'error': error.toString(),
        }),
      );
    }
  }

  void _onFrame(Object? frame) {
    if (frame is! String) return;
    Map<String, dynamic> envelope;
    try {
      envelope = Map<String, dynamic>.from(jsonDecode(frame) as Map);
    } catch (error) {
      _debug('ignored invalid frame: $error');
      return;
    }
    final name = envelope['event']?.toString() ?? '';
    final rawData = envelope['data'];
    Object? data = rawData;
    if (rawData is String) {
      try {
        data = jsonDecode(rawData);
      } catch (_) {
        data = rawData;
      }
    }
    final map = data is Map
        ? Map<String, dynamic>.from(data)
        : <String, dynamic>{};
    _markSocketActivity();
    if (name == 'pusher:ping') {
      _send('pusher:pong', const {});
      return;
    }
    if (name == 'pusher:pong') return;
    if (name == 'pusher:connection_established') {
      _socketId = map['socket_id']?.toString();
      final timeoutSeconds = int.tryParse(
        map['activity_timeout']?.toString() ?? '',
      );
      if (timeoutSeconds != null && timeoutSeconds > 0) {
        _activityTimeout = Duration(seconds: timeoutSeconds);
      }
      _armActivityTimer();
      _attempt = 0;
      _setState(ChatConnectionState.connected);
      lastError = null;
      _debug('connected socket=$_socketId');
      for (final id in _wantedConversations) {
        unawaited(_subscribePrivate('private-conversation.$id'));
      }
      if (_wantedUserId case final userId?) {
        unawaited(_subscribePrivate('private-user.$userId'));
      }
      unawaited(_subscribePrivate('presence-chat.presence'));
      return;
    }
    if (name == 'pusher_internal:subscription_succeeded') {
      final channel = envelope['channel']?.toString();
      if (channel != null) {
        _pendingChannels.remove(channel);
        _subscribedChannels.add(channel);
        _debug('subscribed $channel');
      }
    }
    if (name == 'pusher:error' ||
        name == 'pusher_internal:subscription_error') {
      final channel = envelope['channel']?.toString();
      if (channel != null) _pendingChannels.remove(channel);
      lastError = map['message']?.toString() ?? 'Reverb protocol error';
      _debug('$name: $lastError');
      _lost('$name: $lastError');
      return;
    }
    if (name == 'message.sent' ||
        name.startsWith('conversation.') ||
        name.startsWith('message.')) {
      _debug('received $name channel=${envelope['channel']}');
    }
    _events.add(
      ChatRealtimeEvent(name, {
        ...map,
        if (envelope['channel'] != null) '_channel': envelope['channel'],
      }),
    );
  }

  void _send(
    String event,
    Map<String, dynamic> data, {
    String? channel,
    bool encodeData = false,
  }) {
    _channel?.sink.add(
      jsonEncode({
        'event': event,
        'data': encodeData ? jsonEncode(data) : data,
        'channel': ?channel,
      }),
    );
  }

  void _markSocketActivity() {
    if (_socketId == null) return;
    _pongTimer?.cancel();
    _pongTimer = null;
    _armActivityTimer();
  }

  void _armActivityTimer() {
    _activityTimer?.cancel();
    if (_closed || _socketId == null) return;
    _activityTimer = Timer(_activityTimeout, () {
      if (_closed || _socketId == null) return;
      _debug('idle for ${_activityTimeout.inSeconds}s; sending ping');
      _send('pusher:ping', const {});
      _pongTimer?.cancel();
      _pongTimer = Timer(const Duration(seconds: 10), () {
        _lost('Heartbeat timeout');
      });
    });
  }

  void _cancelHeartbeat() {
    _activityTimer?.cancel();
    _activityTimer = null;
    _pongTimer?.cancel();
    _pongTimer = null;
  }

  void _lost([String? reason]) {
    if (_closed || _handlingLoss) return;
    _handlingLoss = true;
    _subscription?.cancel();
    _subscription = null;
    _channel = null;
    _socketId = null;
    _cancelHeartbeat();
    _subscribedChannels.clear();
    _pendingChannels.clear();
    _attempt++;
    lastError = reason;
    _setState(ChatConnectionState.reconnecting);
    _debug(reason ?? 'connection lost');
    final seconds = (1 << (_attempt.clamp(1, 5) - 1)).clamp(1, 30);
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(seconds: seconds), connect);
  }

  Future<void> disconnect() async {
    _reconnectTimer?.cancel();
    _cancelHeartbeat();
    await _subscription?.cancel();
    await _channel?.sink.close();
    _channel = null;
    _socketId = null;
    _subscribedChannels.clear();
    _pendingChannels.clear();
    _handlingLoss = false;
    _setState(ChatConnectionState.disconnected);
  }

  void _setState(ChatConnectionState value) {
    state = value;
    _states.add(value);
  }

  void _debug(String message) {
    if (kDebugMode) debugPrint('[ChatRealtime] $message');
  }

  Future<void> dispose() async {
    _closed = true;
    await disconnect();
    await _events.close();
    await _states.close();
  }
}
