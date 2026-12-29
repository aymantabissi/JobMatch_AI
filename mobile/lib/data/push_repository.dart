import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dio_client.dart';
import '../core/platform/web_push.dart';

final pushRepositoryProvider = Provider<PushRepository>((ref) {
  return PushRepository(ref.read(dioProvider));
});

enum PushStatus {
  /// Not a browser, or a browser without Web Push.
  unsupported,

  /// The server has no VAPID keys (push off on this server).
  unavailable,

  /// The user blocked notifications for this site (only the browser
  /// settings can change it).
  blocked,
  off,
  on,
}

/// Browser notifications (Web Push), see web/push.js and backend /api/push.
class PushRepository {
  final Dio dio;
  PushRepository(this.dio);

  Future<String?> _publicKey() async {
    final response = await dio.get('/push/public-key');
    final data = response.data;
    if (data is Map && data['enabled'] == true) return data['publicKey']?.toString();
    return null;
  }

  Future<void> _send(String subscriptionJson) async {
    final sub = jsonDecode(subscriptionJson) as Map<String, dynamic>;
    await dio.post('/push/subscribe', data: {
      'endpoint': sub['endpoint'],
      'keys': sub['keys'],
    });
  }

  Future<PushStatus> status() async {
    if (!BrowserPush.supported) return PushStatus.unsupported;
    if (BrowserPush.permission == 'denied') return PushStatus.blocked;
    if (await _publicKey() == null) return PushStatus.unavailable;
    final current = await BrowserPush.current();
    return current != null && BrowserPush.permission == 'granted'
        ? PushStatus.on
        : PushStatus.off;
  }

  /// Asks the browser permission, then registers this browser on the server.
  Future<PushStatus> enable() async {
    final key = await _publicKey();
    if (key == null) return PushStatus.unavailable;
    final sub = await BrowserPush.subscribe(key);
    if (sub == null) {
      return BrowserPush.permission == 'denied' ? PushStatus.blocked : PushStatus.off;
    }
    await _send(sub);
    return PushStatus.on;
  }

  Future<PushStatus> disable() async {
    final endpoint = await BrowserPush.unsubscribe();
    if (endpoint != null) {
      await dio.post('/push/unsubscribe', data: {'endpoint': endpoint});
    }
    return PushStatus.off;
  }

  /// After sign-in: if this browser is already subscribed, the server links
  /// it to the user again (e.g. the server lost it). Never throws.
  Future<void> resync() async {
    try {
      if (BrowserPush.permission != 'granted') return;
      final sub = await BrowserPush.current();
      if (sub != null) await _send(sub);
    } catch (_) {}
  }

  /// Logout: this browser must stop receiving the user's notifications
  /// (someone else may use it). Never throws.
  Future<void> forgetBrowser() async {
    try {
      await disable().timeout(const Duration(seconds: 5));
    } catch (_) {}
  }
}
