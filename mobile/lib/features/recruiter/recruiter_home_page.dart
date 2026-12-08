import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dio_client.dart';
import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../models/job.dart';
import '../../providers/auth_provider.dart';
import '../../providers/job_providers.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/application_widgets.dart';
import '../../widgets/job_widgets.dart';

class RecruiterHomePage extends ConsumerWidget {
  const RecruiterHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider.select((s) => s.user));
    final firstName = user?.firstName ?? '';
    final company = user?.companyName;

    final async = ref.watch(myJobsProvider);
    final jobs = async.value ?? const <Job>[];

    final open = jobs.where((j) => j.active).length;
    final closed = jobs.length - open;
    final applicants = jobs.fold<int>(0, (sum, j) => sum + j.applicants);

    void postJob() => context.go('/recruiter/jobs/new');
    void openJob(Job job) => context.go('/recruiter/jobs/${job.id}');

    final postButton = ElevatedButton.icon(
      onPressed: postJob,
      icon: const Icon(Icons.add, size: 20),
      label: const Text('Post a job'),
    );

    final Widget jobsSection;
    if (async.hasError && !async.hasValue) {
      jobsSection = MessageBlock(
        icon: Icons.cloud_off_outlined,
        title: 'Could not load your jobs',
        message: apiError(async.error!),
        actionLabel: 'Retry',
        onAction: () => ref.invalidate(myJobsProvider),
      );
    } else if (!async.hasValue) {
      jobsSection = const LoadingBlock();
    } else if (jobs.isEmpty) {
      jobsSection = MessageBlock(
        icon: Icons.work_outline,
        title: 'No job posts yet',
        message: 'Publish your first job to start receiving applications.',
        actionLabel: 'Post a job',
        onAction: postJob,
      );
    } else if (context.isMobile) {
      jobsSection = Column(
        children: [
          for (final job in jobs)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _JobPostCard(job: job, onTap: () => openJob(job)),
            ),
        ],
      );
    } else {
      jobsSection = _JobPostTable(jobs: jobs, onTap: openJob);
    }

    return AppShell(
      selectedIndex: 0,
      headerAction: postButton,
      destinations: const [
        ShellDestination(
          Icons.dashboard_outlined,
          Icons.dashboard,
          'Dashboard',
        ),
        ShellDestination(Icons.work_outline, Icons.work, 'Jobs'),
        ShellDestination(Icons.people_outline, Icons.people, 'Candidates'),
      ],
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(myJobsProvider.future),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: 28),
          child: MaxWidthBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          firstName.isEmpty
                              ? 'Welcome'
                              : 'Welcome, $firstName',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          company == null || company.isEmpty
                              ? 'Here is what is happening with your jobs.'
                              : '$company · hiring dashboard',
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ],
                    ),
                    if (context.isMobile)
                      SizedBox(width: double.infinity, child: postButton),
                  ],
                ),
                const SizedBox(height: 24),
                _StatsGrid(
                  stats: [
                    _Stat(Icons.work_outline, 'Open jobs', '$open'),
                    _Stat(Icons.people_outline, 'Active applicants',
                        '$applicants'),
                    _Stat(Icons.lock_outline, 'Closed jobs', '$closed'),
                    _Stat(Icons.layers_outlined, 'Total jobs',
                        '${jobs.length}'),
                  ],
                ),
                const SizedBox(height: 28),
                Text(
                  'Your job posts',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                jobsSection,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Stat {
  final IconData icon;
  final String label;
  final String value;
  const _Stat(this.icon, this.label, this.value);
}

class _StatsGrid extends StatelessWidget {
  final List<_Stat> stats;
  const _StatsGrid({required this.stats});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final columns = c.maxWidth >= 900 ? 4 : 2;
        const gap = 16.0;
        final w = (c.maxWidth - gap * (columns - 1)) / columns;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final s in stats)
              SizedBox(
                width: w,
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(s.icon, color: AppColors.primary),
                        const SizedBox(height: 14),
                        Text(
                          s.value,
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        Text(
                          s.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _StatusTag extends StatelessWidget {
  final bool active;
  const _StatusTag(this.active);

  @override
  Widget build(BuildContext context) {
    return active
        ? const JobTag(
            'Open',
            icon: Icons.circle,
            background: AppColors.successSoft,
            foreground: AppColors.success,
          )
        : const JobTag('Closed', icon: Icons.circle_outlined);
  }
}

/// Tablet / desktop: table layout.
class _JobPostTable extends StatelessWidget {
  final List<Job> jobs;
  final ValueChanged<Job> onTap;
  const _JobPostTable({required this.jobs, required this.onTap});

  @override
  Widget build(BuildContext context) {
    const header = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      color: AppColors.muted,
      letterSpacing: 0.4,
    );

    Widget row(List<Widget> cells, {bool isHeader = false}) {
      return Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 20,
          vertical: isHeader ? 12 : 16,
        ),
        child: Row(
          children: [
            Expanded(flex: 5, child: cells[0]),
            Expanded(flex: 3, child: cells[1]),
            Expanded(flex: 2, child: cells[2]),
            Expanded(flex: 2, child: cells[3]),
            SizedBox(width: 40, child: cells[4]),
          ],
        ),
      );
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            color: AppColors.background.withValues(alpha: 0.6),
            child: row(
              isHeader: true,
              const [
                Text('JOB TITLE', style: header),
                Text('LOCATION', style: header),
                Text('APPLICANTS', style: header),
                Text('STATUS', style: header),
                SizedBox(),
              ],
            ),
          ),
          for (final job in jobs) ...[
            const Divider(),
            InkWell(
              onTap: () => onTap(job),
              child: row([
                Row(
                  children: [
                    CompanyAvatar(job, size: 36),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            job.title,
                            overflow: TextOverflow.ellipsis,
                            style:
                                const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            '${job.type} · ${job.postedLabel}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.subtle,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Text(
                  job.remote ? '${job.location} · Remote' : job.location,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.muted),
                ),
                Text(
                  '${job.applicants}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: _StatusTag(job.active),
                ),
                const Icon(Icons.chevron_right, color: AppColors.subtle),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}

/// Mobile: one card per job post.
class _JobPostCard extends StatelessWidget {
  final Job job;
  final VoidCallback onTap;
  const _JobPostCard({required this.job, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CompanyAvatar(job, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          job.title,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          job.remote
                              ? '${job.location} · Remote'
                              : job.location,
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                  _StatusTag(job.active),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(Icons.people_outline,
                      size: 18, color: AppColors.muted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${job.applicants} applicants',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      job.postedLabel,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.subtle,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
