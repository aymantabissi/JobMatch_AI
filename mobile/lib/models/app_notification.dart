import 'application.dart';

/// A notification shown under the bell (named AppNotification so it does
/// not clash with Flutter's own `Notification` class).
class AppNotification {
  final String id;
  final String type; // application_status, new_application, application_withdrawn
  final String title;
  final String message;
  final String link; // page to open, e.g. /candidate/applications
  final ApplicationStatus? status;
  final bool read;
  final DateTime? createdAt;

  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    this.message = '',
    this.link = '',
    this.status,
    this.read = false,
    this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    final status = json['status']?.toString();
    return AppNotification(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      type: json['type']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      message: json['message']?.toString() ?? '',
      link: json['link']?.toString() ?? '',
      status: status == null ? null : ApplicationStatus.fromApi(status),
      read: json['read'] == true,
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '')?.toLocal(),
    );
  }

  AppNotification markedRead() => AppNotification(
        id: id,
        type: type,
        title: title,
        message: message,
        link: link,
        status: status,
        read: true,
        createdAt: createdAt,
      );
}

/// Notifications list + number of unread ones (for the bell badge).
class NotificationsState {
  final List<AppNotification> items;
  final int unreadCount;

  const NotificationsState({this.items = const [], this.unreadCount = 0});
}
