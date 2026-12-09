import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dio_client.dart';
import '../../core/toast.dart';
import '../../data/application_repository.dart';
import '../../data/job_repository.dart';
import '../../models/application.dart';
import '../../models/job.dart';
import '../../providers/job_providers.dart';

// Actions shared by the recruiter pages (dashboard, jobs, candidates,
// applicants of one job).

/// Reload every recruiter screen after a change.
void refreshRecruiterData(WidgetRef ref, {String? jobId}) {
  ref.invalidate(myJobsProvider);
  ref.invalidate(recruiterStatsProvider);
  ref.invalidate(recruiterApplicationsProvider);
  if (jobId != null) {
    ref.invalidate(jobApplicantsProvider(jobId));
  } else {
    ref.invalidate(jobApplicantsProvider);
  }
}

/// Moves an application to [status] (quick action or details sheet).
/// Returns true on success.
Future<bool> moveApplication(
  BuildContext context,
  WidgetRef ref,
  Application application,
  ApplicationStatus status, {
  String note = '',
}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await ref
        .read(applicationRepositoryProvider)
        .updateStatus(application.id, status, note: note);
    ref.invalidate(applicationDetailProvider(application.id));
    refreshRecruiterData(ref, jobId: application.jobId);
    showToast(
      messenger,
      '${application.candidateName.isEmpty ? 'Candidate' : application.candidateName}: ${status.label}',
      type: ToastType.success,
    );
    return true;
  } catch (e) {
    showToast(messenger, apiError(e), type: ToastType.error);
    return false;
  }
}

/// Close an open job, or reopen a closed one.
Future<void> toggleJobOpen(BuildContext context, WidgetRef ref, Job job) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await ref
        .read(jobRepositoryProvider)
        .setStatus(job.id, job.active ? 'closed' : 'open');
    refreshRecruiterData(ref, jobId: job.id);
    showToast(
      messenger,
      job.active ? 'Job closed' : 'Job reopened',
      type: ToastType.success,
    );
  } catch (e) {
    showToast(messenger, apiError(e), type: ToastType.error);
  }
}

/// "⋮" menu of a job post: view applicants, edit, duplicate, close/reopen.
class JobActionsMenu extends ConsumerWidget {
  final Job job;
  const JobActionsMenu({super.key, required this.job});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopupMenuButton<String>(
      tooltip: 'Job actions',
      icon: const Icon(Icons.more_vert),
      onSelected: (value) {
        switch (value) {
          case 'applicants':
            context.go('/recruiter/jobs/${job.id}');
          case 'edit':
            context.go('/recruiter/jobs/${job.id}/edit');
          case 'duplicate':
            context.go('/recruiter/jobs/new?from=${job.id}');
          case 'toggle':
            toggleJobOpen(context, ref, job);
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(
          value: 'applicants',
          child: _MenuRow(Icons.people_outline, 'View applicants'),
        ),
        const PopupMenuItem(
          value: 'edit',
          child: _MenuRow(Icons.edit_outlined, 'Edit'),
        ),
        const PopupMenuItem(
          value: 'duplicate',
          child: _MenuRow(Icons.copy_outlined, 'Duplicate'),
        ),
        // Closed by an admin: only an admin can reopen it
        if (!job.blockedByAdmin)
          PopupMenuItem(
            value: 'toggle',
            child: job.active
                ? const _MenuRow(Icons.lock_outline, 'Close job')
                : const _MenuRow(Icons.lock_open, 'Reopen job'),
          ),
      ],
    );
  }
}

/// "⋮" menu of an applicant: next steps + reject, without opening details.
class ApplicantQuickActions extends ConsumerWidget {
  final Application application;
  const ApplicantQuickActions({super.key, required this.application});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final steps = application.status.nextSteps;
    if (steps.isEmpty) return const SizedBox(width: 48);

    return PopupMenuButton<ApplicationStatus>(
      tooltip: 'Quick actions',
      icon: const Icon(Icons.more_vert),
      onSelected: (status) =>
          moveApplication(context, ref, application, status),
      itemBuilder: (_) => [
        for (final s in steps)
          PopupMenuItem(
            value: s,
            child: s == ApplicationStatus.rejected
                ? _MenuRow(Icons.close, s.actionLabel, danger: true)
                : _MenuRow(Icons.arrow_forward, s.actionLabel),
          ),
      ],
    );
  }
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool danger;
  const _MenuRow(this.icon, this.label, {this.danger = false});

  @override
  Widget build(BuildContext context) {
    final color = danger ? const Color(0xFFD13B3B) : null;
    return Row(
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: color),
          ),
        ),
      ],
    );
  }
}
