import 'package:flutter/services.dart';

abstract final class NativeShareService {
  static const _channel = MethodChannel('lume/share');

  static Future<void> share({required String text, String? title}) =>
      _channel.invokeMethod<void>('share', {'text': text, 'title': title});
}
