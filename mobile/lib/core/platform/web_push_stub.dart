/// Not a browser: no Web Push.
class BrowserPush {
  static bool get supported => false;

  /// "granted", "denied", "default" or "unsupported".
  static String get permission => 'unsupported';

  static Future<String?> current() async => null;
  static Future<String?> subscribe(String publicKey) async => null;
  static Future<String?> unsubscribe() async => null;
}
