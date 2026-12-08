import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dio_client.dart';
import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../models/application.dart';
import '../../models/job.dart';
import '../../providers/auth_provider.dart';
import '../../providers/job_providers.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/application_widgets.dart';
import 'job_applicants_page.dart';
import 'recruiter_actions.dart';
import 'recruiter_nav.dart';
import 'recruiter_widgets.dart';

/// Recruiter dashboard: numbers, hiring pipeline, latest applicants and jobs.
class RecruiterHomePage extends ConsumerWidget {
  const RecruiterHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider.select((s) => s.user));
    final firstName = user?.firstName ?? '';
    final company = user?.companyName;

    final statsAsync = ref.watch(recruiterStatsProvider);
    final jobsAsync = ref.watch(myJobsProvider);
    final stats = statsAsync.value;
    final jobs = jobsAsync.value ?? const <Job>[];

    void openJob(Job job) => context.go('/recruiter/jobs/${job.id}');

    Widget sectionTitle(String title, String action, VoidCallback onAction) {
      return Row(
        children: [
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleLarge),
          ),
          TextButton(onPressed: onAction, child: Text(action)),
        ],
      );
    }

    final Widget content;
    if ((statsAsync.hasError && !statsAsync.hasValue) ||
        (jobsAsync.hasError && !jobsAsync.hasValue)) {
      content = MessageBlock(
        icon: Icons.cloud_off_outlined,
        title: 'Could not load your dashboard',
        message: apiError(statsAsync.error ?? jobsAsync.error!),
        actionLabel: 'Retry',
        onAction: () => refreshRecruiterData(ref),
      );
    } else if (stats == null || !jobsAsync.hasValue) {
      content = const LoadingBlock();
    } else if (jobs.isEmpty) {
      content = MessageBlock(
        icon: Icons.work_outline,
        title: 'No job posts yet',
        message: 'Publish your first job to start receiving applications.',
        actionLabel: 'Post a job',
        onAction: () => context.go('/recruiter/jobs/new'),
      );
    } else {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StatsGrid(
            stats: [
              StatItem(Icons.work_outline, 'Open jobs', '${stats.openJobs}'),
              StatItem(Icons.people_outline, 'Active applicants',
                  '${stats.activeApplicants}'),
              StatItem(Icons.fiber_new_outlined, 'New this week',
                  '${stats.newThisWeek}',
                  color: AppColors.warning),
              StatItem(Icons.celebration_outlined, 'Hired',
                  '${stats.count(ApplicationStatus.hired)}',
                  color: AppColors.success),
            ],
          ),
          const SizedBox(height: 20),
          PipelineCard(
            counts: stats.pipeline,
            onTap: (s) => context.go(
              '/recruiter/candidates?status=${s.apiValue}',
            ),
          ),
          const SizedBox(height: 28),
          sectionTitle(
            'Latest applicants',
            'All candidates',
            () => onRecruiterNavigate(context, RecruiterTab.candidates),
          ),
          const SizedBox(height: 8),
          if (stats.recent.isEmpty)
            const MessageBlock(
              icon: Icons.inbox_outlined,
              title: 'No applications yet',
              message: 'New applications will appear here.',
            )
          else
            for (final app in stats.recent)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ApplicantCard(
                  application: app,
                  showJob: true,
                  onTap: () => showApplicantDetails(
                    context,
                    app.id,
                    jobId: app.jobId,
                  ),
                ),
              ),
          const SizedBox(height: 16),
          sectionTitle(
            'Your latest jobs',
            'All jobs',
            () => onRecruiterNavigate(context, RecruiterTab.jobs),
          ),
          const SizedBox(height: 8),
          JobPostList(jobs: jobs.take(5).toList(), onTap: openJob),
        ],
      );
    }

    return AppShell(
      selectedIndex: RecruiterTab.dashboard,
      headerAction: const PostJobButton(),
      destinations: recruiterDestinations,
      onNavigate: onRecruiterNavigate,
      body: RefreshIndicator(
        onRefresh: () async {
          refreshRecruiterData(ref);
          await ref.read(recruiterStatsProvider.future);
        },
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
                      const SizedBox(
                        width: double.infinity,
                        child: PostJobButton(),
                      ),
                  ],
                ),
                const SizedBox(height: 24),
                content,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
