import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../core/repositories/notification_repository.dart';

enum PushPermissionState { unavailable, notDetermined, enabled, denied }

class NotificationReference {
  const NotificationReference({
    required this.type,
    this.referenceType,
    this.referenceId,
    this.data = const {},
  });
  final String type;
  final String? referenceType, referenceId;
  final Map<String, dynamic> data;

  factory NotificationReference.fromMap(Map<String, dynamic> value) =>
      NotificationReference(
        type: value['type']?.toString() ?? 'system',
        referenceType: value['reference_type']?.toString(),
        referenceId: value['reference_id']?.toString(),
        data: value,
      );
}

/// Owns only the FCM transport. Reverb remains the foreground notification
/// source, so foreground FCM messages are not rendered a second time.
class PushNotificationService extends ChangeNotifier {
  PushNotificationService(this._repository, {FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _askedKey = 'lume.push_permission_prompt_asked.v1';
  static const _vapidKey = String.fromEnvironment('FIREBASE_WEB_VAPID_KEY');
  static const _clientEnabled = bool.fromEnvironment('FCM_ENABLED');
  static const _webApiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const _webAppId = String.fromEnvironment('FIREBASE_APP_ID');
  static const _webMessagingSenderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
  );
  static const _webProjectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const _webAuthDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');
  static const _webStorageBucket = String.fromEnvironment(
    'FIREBASE_STORAGE_BUCKET',
  );

  final NotificationRepository _repository;
  final FlutterSecureStorage _storage;
  final _opened = StreamController<NotificationReference>.broadcast();
  StreamSubscription<String>? _refresh;
  StreamSubscription<RemoteMessage>? _openedSubscription;
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  String? _deviceId;
  bool _initialized = false;
  bool _asked = false;
  PushPermissionState _permissionState = PushPermissionState.unavailable;

  Stream<NotificationReference> get opened => _opened.stream;
  PushPermissionState get permissionState => _permissionState;
  bool get configurationReady => _clientEnabled && _platformConfigured;
  bool get shouldOfferInitialPrompt =>
      configurationReady &&
      !_asked &&
      _permissionState == PushPermissionState.notDetermined;
  bool get canRequestPermission =>
      configurationReady &&
      _permissionState == PushPermissionState.notDetermined;

  /// Initializes Firebase and reads permission state without showing a prompt.
  Future<void> prepare() async {
    if (_initialized || !_supported) return;
    _asked = await _storage.read(key: _askedKey) == 'true';
    if (!configurationReady) {
      _setPermission(PushPermissionState.unavailable);
      return;
    }
    try {
      await Firebase.initializeApp(options: _firebaseOptions);
      _initialized = true;
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.getNotificationSettings();
      _setPermission(_mapAuthorization(settings.authorizationStatus));
      _openedSubscription = FirebaseMessaging.onMessageOpenedApp.listen(
        (message) => _opened.add(NotificationReference.fromMap(message.data)),
      );
      // Reverb already updates the in-app center. Listening here keeps the FCM
      // lifecycle active without presenting a duplicate foreground alert.
      _foregroundSubscription = FirebaseMessaging.onMessage.listen((_) {});
      final initial = await messaging.getInitialMessage();
      if (initial != null) {
        _opened.add(NotificationReference.fromMap(initial.data));
      }
      _refresh = messaging.onTokenRefresh.listen(
        (token) => unawaited(_register(token)),
      );
      if (_permissionState == PushPermissionState.enabled) {
        await _registerCurrentToken();
      }
    } catch (error) {
      debugPrint('[FCM] initialization unavailable (${error.runtimeType})');
      _setPermission(PushPermissionState.unavailable);
    }
  }

  Future<PushPermissionState> requestPermission() async {
    await _storage.write(key: _askedKey, value: 'true');
    _asked = true;
    if (!_initialized) await prepare();
    if (!_initialized || _permissionState == PushPermissionState.denied) {
      return _permissionState;
    }
    try {
      final permission = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );
      _setPermission(_mapAuthorization(permission.authorizationStatus));
      if (_permissionState == PushPermissionState.enabled) {
        await _registerCurrentToken();
      }
    } catch (error) {
      debugPrint('[FCM] permission request failed (${error.runtimeType})');
    }
    return _permissionState;
  }

  Future<void> deferInitialPrompt() async {
    _asked = true;
    await _storage.write(key: _askedKey, value: 'true');
    notifyListeners();
  }

  Future<void> refreshPermissionState() async {
    if (!_initialized) await prepare();
    if (!_initialized) return;
    final settings = await FirebaseMessaging.instance.getNotificationSettings();
    _setPermission(_mapAuthorization(settings.authorizationStatus));
  }

  Future<void> _registerCurrentToken() async {
    try {
      final token = await FirebaseMessaging.instance.getToken(
        vapidKey: kIsWeb ? _vapidKey : null,
      );
      if (token != null && token.isNotEmpty) await _register(token);
    } catch (error) {
      debugPrint('[FCM] token registration failed (${error.runtimeType})');
    }
  }

  Future<void> unregisterCurrentDevice() async {
    final id = _deviceId;
    if (id == null) return;
    try {
      await _repository.removeDevice(id);
      _deviceId = null;
    } catch (error) {
      debugPrint('[FCM] device removal failed (${error.runtimeType})');
    }
  }

  Future<void> _register(String token) async {
    _deviceId = await _repository.registerDevice(
      token: token,
      platform: _platform,
    );
  }

  void _setPermission(PushPermissionState value) {
    if (_permissionState == value) return;
    _permissionState = value;
    notifyListeners();
  }

  PushPermissionState _mapAuthorization(AuthorizationStatus status) =>
      switch (status) {
        AuthorizationStatus.authorized ||
        AuthorizationStatus.provisional => PushPermissionState.enabled,
        AuthorizationStatus.denied => PushPermissionState.denied,
        AuthorizationStatus.notDetermined => PushPermissionState.notDetermined,
      };

  bool get _supported =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
  bool get _platformConfigured =>
      !kIsWeb ||
      (_webApiKey.isNotEmpty &&
          _webAppId.isNotEmpty &&
          _webMessagingSenderId.isNotEmpty &&
          _webProjectId.isNotEmpty &&
          _vapidKey.isNotEmpty);

  FirebaseOptions? get _firebaseOptions => !kIsWeb
      ? null
      : FirebaseOptions(
          apiKey: _webApiKey,
          appId: _webAppId,
          messagingSenderId: _webMessagingSenderId,
          projectId: _webProjectId,
          authDomain: _webAuthDomain.isEmpty ? null : _webAuthDomain,
          storageBucket: _webStorageBucket.isEmpty ? null : _webStorageBucket,
        );

  String get _platform => kIsWeb
      ? 'web'
      : defaultTargetPlatform == TargetPlatform.iOS
      ? 'ios'
      : 'android';

  @override
  void dispose() {
    unawaited(_refresh?.cancel());
    unawaited(_openedSubscription?.cancel());
    unawaited(_foregroundSubscription?.cancel());
    unawaited(_opened.close());
    super.dispose();
  }
}
