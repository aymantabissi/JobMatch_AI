import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dio_client.dart';
import '../../core/format.dart';
import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../core/toast.dart';
import '../../models/app_notification.dart';
import '../../providers/notifications_provider.dart';
import '../../widgets/application_widgets.dart';

/// All notifications (candidate and recruiter), newest first.
class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key});

  @override
  ConsumerState<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends ConsumerState<NotificationsPage> {
  bool _unreadOnly = false;

  Future<void> _open(AppNotification n) async {
    final router = GoRouter.of(context);
    await ref.read(notificationsProvider.notifier).markAsRead(n.id);
    if (n.link.isNotEmpty) router.go(n.link);
  }

  Future<void> _markAll() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(notificationsProvider.notifier).markAllAsRead();
    } catch (e) {
      showToast(messenger, apiError(e), type: ToastType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(notificationsProvider);
    final state = async.value;
    final unread = state?.unreadCount ?? 0;
    final items = (state?.items ?? const <AppNotification>[])
        .where((n) => !_unreadOnly || !n.read)
        .toList();

    final List<Widget> body;
    if (async.hasError && !async.hasValue) {
      body = [
        MessageBlock(
          icon: Icons.cloud_off_outlined,
          title: 'Could not load notifications',
          message: apiError(async.error!),
          actionLabel: 'Retry',
          onAction: () => ref.invalidate(notificationsProvider),
        ),
      ];
    } else if (!async.hasValue) {
      body = const [LoadingBlock()];
    } else if (items.isEmpty) {
      body = [
        MessageBlock(
          icon: Icons.notifications_none,
          title: _unreadOnly ? 'All caught up' : 'No notifications yet',
          message: _unreadOnly
              ? 'You have read all your notifications.'
              : 'You will be notified here when something happens with '
                    'your applications.',
        ),
      ];
    } else {
      body = [
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const Divider(),
                _NotificationTile(
                  notification: items[i],
                  onTap: () => _open(items[i]),
                ),
              ],
            ],
          ),
        ),
      ];
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (unread > 0)
            Padding(
              padding: EdgeInsets.only(right: context.pagePadding - 8),
              child: TextButton.icon(
                onPressed: _markAll,
                icon: const Icon(Icons.done_all, size: 18),
                label: Text(context.isMobile ? 'Read all' : 'Mark all as read'),
              ),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () =>
            ref.read(notificationsProvider.notifier).refreshQuietly(),
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 24),
          children: [
            MaxWidthBox(
              maxWidth: 720,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('All'),
                        selected: !_unreadOnly,
                        onSelected: (_) => setState(() => _unreadOnly = false),
                      ),
                      ChoiceChip(
                        label: Text('Unread ($unread)'),
                        selected: _unreadOnly,
                        onSelected: (_) => setState(() => _unreadOnly = true),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ...body,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final AppNotification notification;
  final VoidCallback onTap;

  const _NotificationTile({required this.notification, required this.onTap});

  /// Icon + colours: same as the status chips for application updates
  (Color, Color, IconData) get _style {
    final n = notification;
    if (n.type == 'new_application') {
      return (AppColors.primarySoft, AppColors.primary, Icons.person_add_alt);
    }
    if (n.type == 'application_withdrawn') {
      return (AppColors.background, AppColors.muted, Icons.undo);
    }
    if (n.type == 'new_matches') {
      return (AppColors.successSoft, AppColors.success, Icons.auto_awesome);
    }
    if (n.type == 'job_pending') {
      // Admin: a recruiter's job waits for review
      return (
        AppColors.warningSoft,
        AppColors.warning,
        Icons.fact_check_outlined,
      );
    }
    if (n.type == 'job_moderated') {
      // An admin closed / removed one of my jobs
      return (AppColors.warningSoft, AppColors.warning, Icons.gavel_outlined);
    }
    if (n.status != null) return statusStyle(n.status!);
    return (AppColors.primarySoft, AppColors.primary, Icons.notifications);
  }

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final (bg, fg, icon) = _style;

    return InkWell(
      onTap: onTap,
      child: Container(
        color: n.read ? null : AppColors.primarySoft.withValues(alpha: 0.45),
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: bg,
              child: Icon(icon, color: fg, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    n.title,
                    style: TextStyle(
                      fontWeight: n.read ? FontWeight.w600 : FontWeight.w800,
                    ),
                  ),
                  if (n.message.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      n.message,
                      style: const TextStyle(color: AppColors.muted),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    timeAgo(n.createdAt),
                    style: const TextStyle(
                      color: AppColors.subtle,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            if (!n.read)
              Container(
                margin: const EdgeInsets.only(left: 8, top: 6),
                width: 10,
                height: 10,
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
