import 'dart:js_interop';

@JS('lumeShare')
external JSPromise<JSAny?> _lumeShare(String text, String title);

abstract final class NativeShareService {
  static Future<void> share({required String text, String? title}) async {
    await _lumeShare(text, title ?? 'Lume').toDart;
  }
}
