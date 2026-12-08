import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/dio_client.dart';
import '../../core/toast.dart';
import '../../models/job.dart';
import '../../providers/auth_provider.dart';
import '../../providers/job_providers.dart';
import '../../providers/saved_jobs_provider.dart';
import 'apply_sheet.dart';

// Actions shared by the job search page, the job details page and the
// saved jobs page.

/// Ids of the jobs the candidate has an active application for.
Set<String> appliedJobIds(WidgetRef ref) {
  // Visitors (public /jobs page) have no applications
  final loggedIn = ref.watch(authProvider.select((s) => s.user != null));
  if (!loggedIn) return const {};

  final applications = ref.watch(myApplicationsProvider).value ?? const [];
  return {
    for (final a in applications)
      if (a.status.isActive) a.jobId,
  };
}

/// "Apply" button behaviour:
/// - imported job (Remotive, Jooble) -> open the original job page
/// - visitor not logged in -> go to sign in
/// - candidate -> apply form inside JobMatch
Future<void> applyToJob(BuildContext context, WidgetRef ref, Job job) async {
  final messenger = ScaffoldMessenger.of(context);

  if (job.isExternal) {
    final url = job.externalUrl;
    final ok = url != null &&
        await launchUrl(
          Uri.parse(url),
          mode: LaunchMode.externalApplication,
          webOnlyWindowName: '_blank',
        );
    if (!ok) {
      showToast(messenger, "Impossible d'ouvrir l'offre", type: ToastType.error);
    }
    return;
  }

  if (ref.read(authProvider).user == null) {
    showToast(messenger, 'Sign in or create an account to apply');
    if (context.mounted) context.go('/login');
    return;
  }

  if (context.mounted) await showApplySheet(context, job);
}

/// Bookmark button: saves / unsaves the job on the server.
Future<void> toggleSavedJob(BuildContext context, WidgetRef ref, Job job) async {
  final messenger = ScaffoldMessenger.of(context);

  if (ref.read(authProvider).user == null) {
    showToast(messenger, 'Sign in to save jobs');
    if (context.mounted) context.go('/login');
    return;
  }

  try {
    final saved = await ref.read(savedJobsProvider.notifier).toggle(job);
    showToast(
      messenger,
      saved ? 'Saved to your jobs' : 'Removed from saved jobs',
      type: saved ? ToastType.success : ToastType.info,
    );
  } catch (e) {
    showToast(messenger, apiError(e), type: ToastType.error);
  }
}
