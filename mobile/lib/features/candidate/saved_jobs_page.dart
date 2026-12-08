import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dio_client.dart';
import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../models/saved_job.dart';
import '../../providers/saved_jobs_provider.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/application_widgets.dart';
import '../../widgets/job_widgets.dart';
import 'candidate_nav.dart';
import 'job_actions.dart';
import 'job_details_page.dart';

enum _Filter { all, open, closed }

/// Candidate: "Saved jobs" tab (bookmarks stored on the server).
class SavedJobsPage extends ConsumerStatefulWidget {
  const SavedJobsPage({super.key});

  @override
  ConsumerState<SavedJobsPage> createState() => _SavedJobsPageState();
}

class _SavedJobsPageState extends ConsumerState<SavedJobsPage> {
  _Filter _filter = _Filter.all;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(savedJobsProvider);
    final applied = appliedJobIds(ref);

    final all = async.value ?? const <SavedJob>[];
    final open = all.where((s) => s.job.active).toList();
    final closed = all.where((s) => !s.job.active).toList();
    final shown = switch (_filter) {
      _Filter.all => all,
      _Filter.open => open,
      _Filter.closed => closed,
    };

    final List<Widget> body;
    if (async.hasError && !async.hasValue) {
      body = [
        MessageBlock(
          icon: Icons.cloud_off_outlined,
          title: 'Could not load your saved jobs',
          message: apiError(async.error!),
          actionLabel: 'Retry',
          onAction: () => ref.invalidate(savedJobsProvider),
        ),
      ];
    } else if (!async.hasValue) {
      body = const [LoadingBlock()];
    } else if (all.isEmpty) {
      body = [
        MessageBlock(
          icon: Icons.bookmark_border,
          title: 'No saved jobs yet',
          message: 'Tap the bookmark icon on a job to keep it here and '
              'apply later.',
          actionLabel: 'Find jobs',
          onAction: () => onCandidateNavigate(context, CandidateTab.findJobs),
        ),
      ];
    } else if (shown.isEmpty) {
      body = [
        MessageBlock(
          icon: Icons.filter_alt_off_outlined,
          title: 'Nothing here',
          message: _filter == _Filter.closed
              ? 'None of your saved jobs is closed.'
              : 'All your saved jobs are closed.',
          actionLabel: 'Show all',
          onAction: () => setState(() => _filter = _Filter.all),
        ),
      ];
    } else {
      body = [
        for (final s in shown)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: JobCard(
              job: s.job,
              saved: true,
              applied: applied.contains(s.job.id),
              note: s.savedLabel,
              onToggleSave: () => toggleSavedJob(context, ref, s.job),
              onTap: () => JobDetailsPage.open(context, s.job),
            ),
          ),
      ];
    }

    Widget chip(_Filter value, String label, int count) => ChoiceChip(
          label: Text('$label ($count)'),
          selected: _filter == value,
          onSelected: (_) => setState(() => _filter = value),
        );

    return AppShell(
      selectedIndex: CandidateTab.saved,
      destinations: candidateDestinations,
      onNavigate: onCandidateNavigate,
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(savedJobsProvider.future),
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 24),
          children: [
            MaxWidthBox(
              maxWidth: 820,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Saved jobs',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Jobs you bookmarked. Closed jobs stay here so you '
                    'keep track of them.',
                    style: TextStyle(color: AppColors.muted),
                  ),
                  const SizedBox(height: 16),
                  if (all.isNotEmpty) ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        chip(_Filter.all, 'All', all.length),
                        chip(_Filter.open, 'Open', open.length),
                        chip(_Filter.closed, 'Closed', closed.length),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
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
