import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/notification_repository.dart';
import '../models/app_notification.dart';
import 'job_providers.dart';

/// How often the app asks the server for new notifications.
/// null = never (used by the widget tests).
final notificationPollIntervalProvider = Provider<Duration?>(
  (ref) => const Duration(seconds: 30),
);

/// Notifications of the logged-in user (candidate or recruiter).
/// Kept alive by the bell in the header, refreshed every 30 s.
class NotificationsNotifier extends AsyncNotifier<NotificationsState> {
  @override
  Future<NotificationsState> build() async {
    final interval = ref.watch(notificationPollIntervalProvider);
    if (interval != null) {
      final timer = Timer.periodic(interval, (_) => refreshQuietly());
      ref.onDispose(timer.cancel);
    }
    return ref.read(notificationRepositoryProvider).list();
  }

  /// Reload without showing a loading state (polling, pull-to-refresh).
  Future<void> refreshQuietly() async {
    try {
      final previousUnread = state.value?.unreadCount ?? 0;
      final fresh = await ref.read(notificationRepositoryProvider).list();
      state = AsyncData(fresh);

      // Something new happened: the related pages must reload too
      if (fresh.unreadCount > previousUnread) {
        ref.invalidate(myApplicationsProvider);
        ref.invalidate(myJobsProvider);
      }
    } catch (_) {
      // offline / server down: keep what we have, try again next time
    }
  }

  Future<void> markAsRead(String id) async {
    final current = state.value;
    if (current == null) return;
    final target = current.items.where((n) => n.id == id).firstOrNull;
    if (target == null || target.read) return;

    // Update the screen first, then the server
    state = AsyncData(NotificationsState(
      items: [for (final n in current.items) n.id == id ? n.markedRead() : n],
      unreadCount: (current.unreadCount - 1).clamp(0, 1 << 30),
    ));
    try {
      await ref.read(notificationRepositoryProvider).markAsRead(id);
    } catch (_) {
      state = AsyncData(current);
    }
  }

  Future<void> markAllAsRead() async {
    final current = state.value;
    if (current == null || current.unreadCount == 0) return;

    state = AsyncData(NotificationsState(
      items: [for (final n in current.items) n.markedRead()],
      unreadCount: 0,
    ));
    try {
      await ref.read(notificationRepositoryProvider).markAllAsRead();
    } catch (_) {
      state = AsyncData(current);
      rethrow;
    }
  }
}

final notificationsProvider =
    AsyncNotifierProvider.autoDispose<NotificationsNotifier, NotificationsState>(
  NotificationsNotifier.new,
);

/// Number shown on the bell.
final unreadNotificationsProvider = Provider.autoDispose<int>((ref) {
  return ref.watch(notificationsProvider).value?.unreadCount ?? 0;
});
