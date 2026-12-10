import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dio_client.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/responsive.dart';
import '../../data/admin_repository.dart';
import '../../models/admin.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/application_widgets.dart';
import '../recruiter/recruiter_widgets.dart';
import 'admin_widgets.dart';

/// Admin home: platform numbers, sign-ups, hiring pipeline, newest accounts.
class AdminDashboardPage extends ConsumerWidget {
  const AdminDashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(adminStatsProvider);
    final stats = statsAsync.value;

    final Widget content;
    if (statsAsync.hasError && stats == null) {
      content = MessageBlock(
        icon: Icons.cloud_off_outlined,
        title: 'Could not load the dashboard',
        message: apiError(statsAsync.error!),
        actionLabel: 'Retry',
        onAction: () => ref.invalidate(adminStatsProvider),
      );
    } else if (stats == null) {
      content = const LoadingBlock();
    } else {
      content = _Content(stats: stats);
    }

    return AppShell(
      selectedIndex: AdminTab.dashboard,
      destinations: adminDestinations,
      onNavigate: onAdminNavigate,
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(adminStatsProvider.future),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: 28),
          child: MaxWidthBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AdminHeader(
                  title: 'Admin dashboard',
                  subtitle: 'Everything happening on JobMatch AI.',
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

class _Content extends StatelessWidget {
  final AdminStats stats;
  const _Content({required this.stats});

  @override
  Widget build(BuildContext context) {
    final s = stats;
    final score = s.averageMatchScore;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Anti-spam review queue: the first thing to handle
        if (s.pendingJobs > 0) ...[
          _ReviewQueueBanner(count: s.pendingJobs),
          const SizedBox(height: 20),
        ],
        StatsGrid(
          stats: [
            StatItem(Icons.group_outlined, 'Users', '${s.users}'),
            StatItem(Icons.work_outline, 'Open jobs', '${s.openJobs}'),
            StatItem(Icons.send_outlined, 'Applications', '${s.applications}'),
            StatItem(
              Icons.auto_awesome_outlined,
              'Average match',
              score == null ? '–' : '$score%',
              color: AppColors.success,
            ),
          ],
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, c) {
            final chart = SignupChart(days: s.signups);
            final breakdown = _Breakdown(stats: s);
            if (c.maxWidth < 760) {
              return Column(
                children: [chart, const SizedBox(height: 16), breakdown],
              );
            }
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(flex: 3, child: chart),
                  const SizedBox(width: 16),
                  Expanded(flex: 2, child: breakdown),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 20),
        PipelineCard(counts: s.pipeline),
        const SizedBox(height: 28),
        Row(
          children: [
            Expanded(
              child: Text(
                'Newest accounts',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            TextButton(
              onPressed: () => onAdminNavigate(context, AdminTab.users),
              child: const Text('All users'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: [
              for (var i = 0; i < s.recentUsers.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                ListTile(
                  title: Text(
                    s.recentUsers[i].fullName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    s.recentUsers[i].email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (!context.isMobile)
                        Text(
                          timeAgo(s.recentUsers[i].createdAt),
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      RoleTag(s.recentUsers[i].role),
                    ],
                  ),
                  onTap: () => context.go(
                    '/admin/users?q=${Uri.encodeQueryComponent(s.recentUsers[i].email)}',
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Who uses the platform + account health.
class _Breakdown extends StatelessWidget {
  final AdminStats stats;
  const _Breakdown({required this.stats});

  @override
  Widget build(BuildContext context) {
    final s = stats;

    Widget row(IconData icon, String label, String value, {Color? color}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Icon(icon, size: 20, color: color ?? AppColors.subtle),
            const SizedBox(width: 10),
            Expanded(child: Text(label)),
            Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
          ],
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Accounts', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            row(Icons.person_outline, 'Candidates', '${s.candidates}'),
            row(
              Icons.business_center_outlined,
              'Recruiters',
              '${s.recruiters}',
            ),
            row(
              Icons.fiber_new_outlined,
              'New this week',
              '${s.newUsersThisWeek}',
            ),
            const Divider(height: 20),
            row(
              Icons.verified_user_outlined,
              '2FA turned on',
              '${s.twoFactor}',
              color: AppColors.success,
            ),
            row(
              Icons.mark_email_unread_outlined,
              'Email not verified',
              '${s.unverified}',
              color: AppColors.warning,
            ),
            row(
              Icons.block,
              'Suspended',
              '${s.suspended}',
              color: AppColors.danger,
            ),
            const Divider(height: 20),
            row(
              Icons.storefront_outlined,
              'Jobs posted on JobMatch',
              '${s.internalJobs}',
            ),
            row(Icons.public, 'Imported jobs', '${s.externalJobs}'),
          ],
        ),
      ),
    );
  }
}

/// "3 jobs waiting for review" + shortcut to the queue.
class _ReviewQueueBanner extends StatelessWidget {
  final int count;
  const _ReviewQueueBanner({required this.count});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.warningSoft,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 12,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.fact_check_outlined, color: AppColors.warning),
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    count == 1
                        ? '1 job is waiting for your review'
                        : '$count jobs are waiting for your review',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
            ElevatedButton(
              onPressed: () => context.go('/admin/jobs?moderation=pending'),
              child: const Text('Review now'),
            ),
          ],
        ),
      ),
    );
  }
}
