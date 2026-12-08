import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../models/application.dart';

(Color, Color, IconData) statusStyle(ApplicationStatus s) => switch (s) {
      ApplicationStatus.submitted => (
          AppColors.primarySoft,
          AppColors.primary,
          Icons.send_rounded,
        ),
      ApplicationStatus.inReview => (
          AppColors.primarySoft,
          AppColors.primary,
          Icons.visibility_outlined,
        ),
      ApplicationStatus.shortlisted ||
      ApplicationStatus.interview ||
      ApplicationStatus.offer =>
        (
          AppColors.warningSoft,
          AppColors.warning,
          s == ApplicationStatus.interview
              ? Icons.event_outlined
              : Icons.star_outline,
        ),
      ApplicationStatus.hired => (
          AppColors.successSoft,
          AppColors.success,
          Icons.celebration_outlined,
        ),
      ApplicationStatus.rejected => (
          const Color(0xFFFDECEC),
          AppColors.danger,
          Icons.close,
        ),
      ApplicationStatus.withdrawn => (
          AppColors.background,
          AppColors.muted,
          Icons.undo,
        ),
    };

class StatusChip extends StatelessWidget {
  final ApplicationStatus status;
  const StatusChip(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = statusStyle(status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              status.label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Main steps shown as a progress bar (Applied → Viewed → … → Hired).
class StatusProgress extends StatelessWidget {
  final ApplicationStatus status;
  const StatusProgress(this.status, {super.key});

  static const _steps = [
    ApplicationStatus.submitted,
    ApplicationStatus.inReview,
    ApplicationStatus.shortlisted,
    ApplicationStatus.interview,
    ApplicationStatus.offer,
    ApplicationStatus.hired,
  ];

  @override
  Widget build(BuildContext context) {
    final index = _steps.indexOf(status);
    final stopped = index == -1; // rejected / withdrawn

    return Row(
      children: [
        for (var i = 0; i < _steps.length; i++) ...[
          Expanded(
            child: Container(
              height: 6,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(3),
                color: !stopped && i <= index
                    ? (status == ApplicationStatus.hired
                        ? AppColors.success
                        : AppColors.primary)
                    : AppColors.divider,
              ),
            ),
          ),
          if (i < _steps.length - 1) const SizedBox(width: 4),
        ],
      ],
    );
  }
}

/// Vertical history: every status change with date and note.
class StatusTimeline extends StatelessWidget {
  final List<ApplicationEvent> history;
  const StatusTimeline(this.history, {super.key});

  @override
  Widget build(BuildContext context) {
    // Newest first
    final events = history.reversed.toList();

    return Column(
      children: [
        for (var i = 0; i < events.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 28,
                  child: Column(
                    children: [
                      Container(
                        margin: const EdgeInsets.only(top: 2),
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i == 0
                              ? statusStyle(events[i].status).$2
                              : AppColors.surface,
                          border: Border.all(
                            color: statusStyle(events[i].status).$2,
                            width: 2,
                          ),
                        ),
                      ),
                      if (i < events.length - 1)
                        Expanded(
                          child: Container(
                            width: 2,
                            color: AppColors.divider,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          events[i].status.label,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          formatDateTime(events[i].at),
                          style: const TextStyle(
                            color: AppColors.subtle,
                            fontSize: 12.5,
                          ),
                        ),
                        if (events[i].note.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            events[i].note,
                            style: const TextStyle(color: AppColors.muted),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Generic loading / error / empty blocks used by the list pages.
class LoadingBlock extends StatelessWidget {
  const LoadingBlock({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 48),
      child: Center(child: CircularProgressIndicator()),
    );
  }
}

class MessageBlock extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const MessageBlock({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          children: [
            Icon(icon, size: 40, color: AppColors.subtle),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted),
            ),
            if (actionLabel != null) ...[
              const SizedBox(height: 16),
              OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}
