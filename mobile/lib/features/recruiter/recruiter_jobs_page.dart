import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dio_client.dart';
import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../models/job.dart';
import '../../providers/job_providers.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/application_widgets.dart';
import 'recruiter_nav.dart';
import 'recruiter_widgets.dart';

enum _JobFilter { all, open, closed }

enum _JobSort { newest, applicants }

/// Recruiter "Jobs" tab: all my job posts with search, filters and sort.
class RecruiterJobsPage extends ConsumerStatefulWidget {
  const RecruiterJobsPage({super.key});

  @override
  ConsumerState<RecruiterJobsPage> createState() => _RecruiterJobsPageState();
}

class _RecruiterJobsPageState extends ConsumerState<RecruiterJobsPage> {
  final _search = TextEditingController();
  _JobFilter _filter = _JobFilter.all;
  _JobSort _sort = _JobSort.newest;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Job> _apply(List<Job> jobs) {
    final q = _search.text.trim().toLowerCase();
    final list = jobs.where((j) {
      if (_filter == _JobFilter.open && !j.active) return false;
      if (_filter == _JobFilter.closed && j.active) return false;
      if (q.isNotEmpty &&
          !j.title.toLowerCase().contains(q) &&
          !j.location.toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList();

    list.sort(
      (a, b) => _sort == _JobSort.applicants
          ? b.applicants.compareTo(a.applicants)
          : a.postedDaysAgo.compareTo(b.postedDaysAgo),
    );
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(myJobsProvider);
    final all = async.value ?? const <Job>[];
    final shown = _apply(all);
    final open = all.where((j) => j.active).length;

    final Widget body;
    if (async.hasError && !async.hasValue) {
      body = MessageBlock(
        icon: Icons.cloud_off_outlined,
        title: 'Could not load your jobs',
        message: apiError(async.error!),
        actionLabel: 'Retry',
        onAction: () => ref.invalidate(myJobsProvider),
      );
    } else if (!async.hasValue) {
      body = const LoadingBlock();
    } else if (all.isEmpty) {
      body = MessageBlock(
        icon: Icons.work_outline,
        title: 'No job posts yet',
        message: 'Publish your first job to start receiving applications.',
        actionLabel: 'Post a job',
        onAction: () => context.go('/recruiter/jobs/new'),
      );
    } else if (shown.isEmpty) {
      body = MessageBlock(
        icon: Icons.search_off,
        title: 'No jobs match',
        message: 'Try another search or filter.',
        actionLabel: 'Clear',
        onAction: () => setState(() {
          _search.clear();
          _filter = _JobFilter.all;
        }),
      );
    } else {
      body = JobPostList(
        jobs: shown,
        onTap: (job) => context.go('/recruiter/jobs/${job.id}'),
      );
    }

    Widget chip(_JobFilter f, String label) => ChoiceChip(
          label: Text(label),
          selected: _filter == f,
          onSelected: (_) => setState(() => _filter = f),
        );

    return AppShell(
      selectedIndex: RecruiterTab.jobs,
      headerAction: const PostJobButton(),
      destinations: recruiterDestinations,
      onNavigate: onRecruiterNavigate,
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(myJobsProvider.future),
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 28),
          children: [
            MaxWidthBox(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Job posts',
                      style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 4),
                  Text(
                    '$open open · ${all.length - open} closed',
                    style: const TextStyle(color: AppColors.muted),
                  ),
                  if (context.isMobile) ...[
                    const SizedBox(height: 16),
                    const SizedBox(
                      width: double.infinity,
                      child: PostJobButton(),
                    ),
                  ],
                  const SizedBox(height: 20),
                  TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search by title or location',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      suffixIcon: _search.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear',
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: () =>
                                  setState(() => _search.clear()),
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      chip(_JobFilter.all, 'All (${all.length})'),
                      chip(_JobFilter.open, 'Open ($open)'),
                      chip(_JobFilter.closed, 'Closed (${all.length - open})'),
                      PopupMenuButton<_JobSort>(
                        tooltip: 'Sort jobs',
                        onSelected: (s) => setState(() => _sort = s),
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: _JobSort.newest,
                            child: Text('Newest first'),
                          ),
                          PopupMenuItem(
                            value: _JobSort.applicants,
                            child: Text('Most applicants'),
                          ),
                        ],
                        child: Chip(
                          avatar: const Icon(Icons.sort, size: 16),
                          label: Text(
                            _sort == _JobSort.newest
                                ? 'Sort: Newest'
                                : 'Sort: Most applicants',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  body,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
