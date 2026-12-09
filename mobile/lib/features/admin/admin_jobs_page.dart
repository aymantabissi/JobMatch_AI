import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/dio_client.dart';
import '../../core/format.dart';
import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../core/toast.dart';
import '../../data/admin_repository.dart';
import '../../models/admin.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/application_widgets.dart';
import '../../widgets/job_widgets.dart';
import 'admin_widgets.dart';

/// Job moderation: every job (posted + imported), close / reopen / delete.
class AdminJobsPage extends ConsumerStatefulWidget {
  const AdminJobsPage({super.key});

  @override
  ConsumerState<AdminJobsPage> createState() => _AdminJobsPageState();
}

class _AdminJobsPageState extends ConsumerState<AdminJobsPage> {
  final _search = TextEditingController();
  AdminJobQuery _query = (q: '', source: null, status: null, page: 1);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _refresh() {
    ref.invalidate(adminJobsProvider);
    ref.invalidate(adminStatsProvider);
  }

  Future<void> _setStatus(AdminJob job, String status) async {
    final closing = status == 'closed';
    final ok = await confirmAdminAction(
      context,
      title: closing ? 'Close "${job.title}"?' : 'Reopen "${job.title}"?',
      message: closing
          ? 'It disappears from the job search and stops accepting '
                'applications.${job.internal ? ' The recruiter is notified and cannot reopen it.' : ' The job import will not reopen it.'}'
          : 'It is visible in the job search again.',
      confirmLabel: closing ? 'Close job' : 'Reopen job',
      danger: closing,
    );
    if (!ok || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(adminRepositoryProvider).setJobStatus(job.id, status);
      showToast(
        messenger,
        closing ? 'Job closed' : 'Job reopened',
        type: ToastType.success,
      );
      _refresh();
    } catch (e) {
      showToast(messenger, apiError(e), type: ToastType.error);
    }
  }

  Future<void> _delete(AdminJob job) async {
    final ok = await confirmAdminAction(
      context,
      title: 'Delete "${job.title}"?',
      message:
          'The job and its ${job.applicants} application(s) are deleted. '
          'The recruiter is notified. This cannot be undone.',
      confirmLabel: 'Delete forever',
      danger: true,
    );
    if (!ok || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(adminRepositoryProvider).deleteJob(job.id);
      showToast(messenger, 'Job deleted', type: ToastType.info);
      _refresh();
    } catch (e) {
      showToast(messenger, apiError(e), type: ToastType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(adminJobsProvider(_query));
    final page = async.value;

    final Widget list;
    if (async.hasError && page == null) {
      list = MessageBlock(
        icon: Icons.cloud_off_outlined,
        title: 'Could not load jobs',
        message: apiError(async.error!),
        actionLabel: 'Retry',
        onAction: _refresh,
      );
    } else if (page == null) {
      list = const LoadingBlock();
    } else if (page.items.isEmpty) {
      list = const MessageBlock(
        icon: Icons.search_off,
        title: 'No jobs found',
        message: 'Try another search or filter.',
      );
    } else {
      list = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Column(
              children: [
                for (var i = 0; i < page.items.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _JobRow(
                    job: page.items[i],
                    onStatus: (s) => _setStatus(page.items[i], s),
                    onDelete: () => _delete(page.items[i]),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          AdminPager(
            page: page.page,
            pages: page.pages,
            total: page.total,
            noun: page.total == 1 ? 'job' : 'jobs',
            onPage: (p) => setState(
              () => _query = (
                q: _query.q,
                source: _query.source,
                status: _query.status,
                page: p,
              ),
            ),
          ),
        ],
      );
    }

    return AppShell(
      selectedIndex: AdminTab.jobs,
      destinations: adminDestinations,
      onNavigate: onAdminNavigate,
      body: RefreshIndicator(
        onRefresh: () async => _refresh(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: 28),
          child: MaxWidthBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AdminHeader(
                  title: 'Jobs',
                  subtitle: 'Posted on JobMatch and imported from job sites.',
                ),
                const SizedBox(height: 20),
                AdminSearchField(
                  controller: _search,
                  hint: 'Title, company or city',
                  onSubmitted: (q) => setState(
                    () => _query = (
                      q: q,
                      source: _query.source,
                      status: _query.status,
                      page: 1,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    AdminFilterChips<String>(
                      options: const [
                        (null, 'All sources'),
                        ('internal', 'JobMatch'),
                        ('external', 'Imported'),
                      ],
                      selected: _query.source,
                      onSelected: (s) => setState(
                        () => _query = (
                          q: _query.q,
                          source: s,
                          status: _query.status,
                          page: 1,
                        ),
                      ),
                    ),
                    AdminFilterChips<String>(
                      options: const [
                        (null, 'Any status'),
                        ('open', 'Open'),
                        ('closed', 'Closed'),
                      ],
                      selected: _query.status,
                      onSelected: (s) => setState(
                        () => _query = (
                          q: _query.q,
                          source: _query.source,
                          status: s,
                          page: 1,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                list,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _JobRow extends StatelessWidget {
  final AdminJob job;
  final ValueChanged<String> onStatus;
  final VoidCallback onDelete;

  const _JobRow({
    required this.job,
    required this.onStatus,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final j = job;
    final by = j.internal
        ? (j.recruiterName == null
              ? 'Posted on JobMatch'
              : 'by ${j.recruiterName} (${j.recruiterEmail})')
        : 'Imported from ${j.source[0].toUpperCase()}${j.source.substring(1)}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  j.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  '${j.company} · ${j.location}',
                  style: const TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    j.open
                        ? const JobTag(
                            'Open',
                            icon: Icons.circle,
                            background: AppColors.successSoft,
                            foreground: AppColors.success,
                          )
                        : JobTag(
                            j.blockedByAdmin ? 'Closed by admin' : 'Closed',
                            icon: j.blockedByAdmin
                                ? Icons.gavel_outlined
                                : Icons.circle_outlined,
                          ),
                    j.internal
                        ? const JobTag(
                            'JobMatch',
                            icon: Icons.storefront_outlined,
                            background: AppColors.primarySoft,
                            foreground: AppColors.primary,
                          )
                        : const JobTag('Imported', icon: Icons.public),
                    if (j.internal)
                      JobTag(
                        '${j.applicants} applicant${j.applicants == 1 ? '' : 's'}',
                        icon: Icons.people_outline,
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '$by · ${formatDate(j.postedAt)}',
                  style: const TextStyle(color: AppColors.subtle, fontSize: 12),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Actions for ${j.title}',
            onSelected: (v) {
              switch (v) {
                case 'close':
                  onStatus('closed');
                case 'open':
                  onStatus('open');
                case 'delete':
                  onDelete();
                case 'source':
                  launchUrl(
                    Uri.parse(j.externalUrl!),
                    webOnlyWindowName: '_blank',
                  );
              }
            },
            itemBuilder: (_) => [
              if (j.open)
                const PopupMenuItem(
                  value: 'close',
                  child: Row(
                    children: [
                      Icon(Icons.gavel_outlined, size: 20),
                      SizedBox(width: 10),
                      Text('Close job'),
                    ],
                  ),
                )
              else
                const PopupMenuItem(
                  value: 'open',
                  child: Row(
                    children: [
                      Icon(Icons.restart_alt, size: 20),
                      SizedBox(width: 10),
                      Text('Reopen job'),
                    ],
                  ),
                ),
              if (j.externalUrl != null)
                const PopupMenuItem(
                  value: 'source',
                  child: Row(
                    children: [
                      Icon(Icons.open_in_new, size: 20),
                      SizedBox(width: 10),
                      Text('View original'),
                    ],
                  ),
                ),
              // Imported jobs would be imported again: close them instead
              if (j.internal)
                const PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(
                        Icons.delete_outline,
                        size: 20,
                        color: AppColors.danger,
                      ),
                      SizedBox(width: 10),
                      Text('Delete', style: TextStyle(color: AppColors.danger)),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
