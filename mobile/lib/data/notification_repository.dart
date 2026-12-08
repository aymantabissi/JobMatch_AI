import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dio_client.dart';
import '../models/app_notification.dart';

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  return NotificationRepository(ref.read(dioProvider));
});

/// Calls to /api/notifications.
class NotificationRepository {
  final Dio dio;

  NotificationRepository(this.dio);

  Future<NotificationsState> list({int limit = 50}) async {
    final response = await dio.get(
      '/notifications',
      queryParameters: {'limit': limit},
    );
    final data = response.data is Map ? response.data as Map : const {};
    final list = data['notifications'];

    return NotificationsState(
      items: list is List
          ? list
              .whereType<Map>()
              .map((e) => AppNotification.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
      unreadCount: (data['unreadCount'] as num?)?.toInt() ?? 0,
    );
  }

  Future<void> markAsRead(String id) => dio.patch('/notifications/$id/read');

  Future<void> markAllAsRead() => dio.patch('/notifications/read-all');
}
