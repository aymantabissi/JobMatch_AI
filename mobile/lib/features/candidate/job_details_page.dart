import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../models/job.dart';
import '../../providers/saved_jobs_provider.dart';
import '../../widgets/job_widgets.dart';
import 'job_actions.dart';

/// Mobile / tablet (and saved jobs page): job details on its own page.
/// Saved / applied state comes from the providers, so it is always in sync.
class JobDetailsPage extends ConsumerWidget {
  final Job job;
  const JobDetailsPage({super.key, required this.job});

  /// Opens the page on top of the current one.
  static Future<void> open(BuildContext context, Job job) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => JobDetailsPage(job: job)),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(savedJobIdsProvider).contains(job.id);
    final applied = appliedJobIds(ref).contains(job.id);

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(title: const Text('Job details')),
      body: SingleChildScrollView(
        child: MaxWidthBox(
          maxWidth: 720,
          padding: EdgeInsets.all(context.pagePadding + 4),
          child: JobDetails(
            job: job,
            saved: saved,
            applied: applied,
            onToggleSave: () => toggleSavedJob(context, ref, job),
            onApply: () => applyToJob(context, ref, job),
            onViewApplication: () {
              final router = GoRouter.of(context);
              Navigator.of(context).pop();
              router.go('/candidate/applications');
            },
          ),
        ),
      ),
    );
  }
}
