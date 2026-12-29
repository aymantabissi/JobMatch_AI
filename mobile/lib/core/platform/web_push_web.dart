import 'dart:js_interop';

/// window.jobmatchPush, defined in web/push.js.
@JS('jobmatchPush')
external _JsPush? get _jsPush;

extension type _JsPush._(JSObject _) implements JSObject {
  external bool supported();
  external String permission();
  external JSPromise<JSString?> current();
  external JSPromise<JSString?> subscribe(String publicKey);
  external JSPromise<JSString?> unsubscribe();
}

/// Web Push of this browser. Subscriptions are JSON strings:
/// {"endpoint": "...", "keys": {"p256dh": "...", "auth": "..."}}.
class BrowserPush {
  static bool get supported => _jsPush?.supported() ?? false;

  /// "granted", "denied", "default" or "unsupported".
  static String get permission => _jsPush?.permission() ?? 'unsupported';

  static Future<String?> current() async =>
      (await _jsPush?.current().toDart)?.toDart;

  /// Asks the permission. null = refused (or not supported).
  static Future<String?> subscribe(String publicKey) async =>
      (await _jsPush?.subscribe(publicKey).toDart)?.toDart;

  /// Returns the old endpoint, or null when there was none.
  static Future<String?> unsubscribe() async =>
      (await _jsPush?.unsubscribe().toDart)?.toDart;
}
