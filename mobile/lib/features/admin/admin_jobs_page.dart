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

/// Job moderation: review queue (anti-spam), close / reopen / delete.
class AdminJobsPage extends ConsumerStatefulWidget {
  /// "pending" opens the review queue (link of the "job to review" alert).
  final String? initialModeration;

  const AdminJobsPage({super.key, this.initialModeration});

  @override
  ConsumerState<AdminJobsPage> createState() => _AdminJobsPageState();
}

class _AdminJobsPageState extends ConsumerState<AdminJobsPage> {
  final _search = TextEditingController();
  late AdminJobQuery _query = (
    q: '',
    source: null,
    status: null,
    moderation: widget.initialModeration,
    page: 1,
  );

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _setQuery({
    String? q,
    String? source,
    String? status,
    String? moderation,
    bool sourceSet = false,
    bool statusSet = false,
    bool moderationSet = false,
    int page = 1,
  }) {
    setState(() {
      _query = (
        q: q ?? _query.q,
        source: sourceSet ? source : _query.source,
        status: statusSet ? status : _query.status,
        moderation: moderationSet ? moderation : _query.moderation,
        page: page,
      );
    });
  }

  void _refresh() {
    ref.invalidate(adminJobsProvider);
    ref.invalidate(adminStatsProvider);
  }

  AdminRepository get _repo => ref.read(adminRepositoryProvider);

  Future<void> _approve(AdminJob job) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _repo.approveJob(job.id);
      showToast(messenger, '"${job.title}" is live', type: ToastType.success);
      _refresh();
    } catch (e) {
      showToast(messenger, apiError(e), type: ToastType.error);
    }
  }

  Future<void> _reject(AdminJob job) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _RejectDialog(title: job.title),
    );
    if (reason == null || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await _repo.rejectJob(job.id, reason);
      showToast(
        messenger,
        'Job not approved · the recruiter was told why',
        type: ToastType.info,
      );
      _refresh();
    } catch (e) {
      showToast(messenger, apiError(e), type: ToastType.error);
    }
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
      await _repo.setJobStatus(job.id, status);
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
      await _repo.deleteJob(job.id);
      showToast(messenger, 'Job deleted', type: ToastType.info);
      _refresh();
    } catch (e) {
      showToast(messenger, apiError(e), type: ToastType.error);
    }
  }

  /// Full post, with the review buttons at the bottom.
  Future<void> _details(AdminJob job) async {
    final action = await showDialog<String>(
      context: context,
      builder: (_) => _JobDetailsDialog(job: job),
    );
    if (action == 'approve') await _approve(job);
    if (action == 'reject') await _reject(job);
  }

  void _onAction(AdminJob job, String action) {
    switch (action) {
      case 'details':
        _details(job);
      case 'approve':
        _approve(job);
      case 'reject':
        _reject(job);
      case 'close':
        _setStatus(job, 'closed');
      case 'open':
        _setStatus(job, 'open');
      case 'delete':
        _delete(job);
      case 'source':
        launchUrl(Uri.parse(job.externalUrl!), webOnlyWindowName: '_blank');
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(adminJobsProvider(_query));
    final page = async.value;
    final queue = _query.moderation == 'pending';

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
      list = queue
          ? const MessageBlock(
              icon: Icons.task_alt,
              title: 'Nothing to review',
              message: 'Every job posted by a recruiter has been checked.',
            )
          : const MessageBlock(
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
                    onAction: (a) => _onAction(page.items[i], a),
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
            onPage: (p) => _setQuery(page: p),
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
                  subtitle:
                      'Every new recruiter job is checked here before '
                      'candidates can see it.',
                ),
                const SizedBox(height: 20),
                AdminSearchField(
                  controller: _search,
                  hint: 'Title, company or city',
                  onSubmitted: (q) => _setQuery(q: q),
                ),
                const SizedBox(height: 12),
                AdminFilterChips<String>(
                  options: const [
                    (null, 'All jobs'),
                    ('pending', 'To review'),
                    ('approved', 'Live'),
                    ('rejected', 'Not approved'),
                  ],
                  selected: _query.moderation,
                  onSelected: (m) =>
                      _setQuery(moderation: m, moderationSet: true),
                ),
                const SizedBox(height: 8),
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
                      onSelected: (s) => _setQuery(source: s, sourceSet: true),
                    ),
                    AdminFilterChips<String>(
                      options: const [
                        (null, 'Any status'),
                        ('open', 'Open'),
                        ('closed', 'Closed'),
                      ],
                      selected: _query.status,
                      onSelected: (s) => _setQuery(status: s, statusSet: true),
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

/// Review state first (it decides if candidates see the job), then status.
Widget _moderationTag(AdminJob j) {
  if (j.pendingReview) {
    return const JobTag(
      'To review',
      icon: Icons.hourglass_top,
      background: AppColors.warningSoft,
      foreground: AppColors.warning,
    );
  }
  if (j.rejected) {
    return const JobTag(
      'Not approved',
      icon: Icons.report_outlined,
      background: Color(0xFFFDECEC),
      foreground: AppColors.danger,
    );
  }
  return j.open
      ? const JobTag(
          'Live',
          icon: Icons.circle,
          background: AppColors.successSoft,
          foreground: AppColors.success,
        )
      : JobTag(
          j.blockedByAdmin ? 'Closed by admin' : 'Closed',
          icon: j.blockedByAdmin ? Icons.gavel_outlined : Icons.circle_outlined,
        );
}

class _JobRow extends StatelessWidget {
  final AdminJob job;
  final ValueChanged<String> onAction;

  const _JobRow({required this.job, required this.onAction});

  @override
  Widget build(BuildContext context) {
    final j = job;
    final by = j.internal
        ? (j.recruiterName == null
              ? 'Posted on JobMatch'
              : 'by ${j.recruiterName} (${j.recruiterEmail})')
        : 'Imported from ${j.source[0].toUpperCase()}${j.source.substring(1)}';

    PopupMenuItem<String> item(
      String value,
      IconData icon,
      String label, {
      Color? color,
    }) => PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: color),
            ),
          ),
        ],
      ),
    );

    return InkWell(
      onTap: () => onAction('details'),
      child: Padding(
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
                      _moderationTag(j),
                      j.internal
                          ? const JobTag(
                              'JobMatch',
                              icon: Icons.storefront_outlined,
                              background: AppColors.primarySoft,
                              foreground: AppColors.primary,
                            )
                          : const JobTag('Imported', icon: Icons.public),
                      if (j.internal && !j.pendingReview)
                        JobTag(
                          '${j.applicants} applicant${j.applicants == 1 ? '' : 's'}',
                          icon: Icons.people_outline,
                        ),
                    ],
                  ),
                  if (j.rejected && j.rejectionReason.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Reason: ${j.rejectionReason}',
                      style: const TextStyle(
                        color: AppColors.danger,
                        fontSize: 13,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    '$by · ${formatDate(j.postedAt)}',
                    style: const TextStyle(
                      color: AppColors.subtle,
                      fontSize: 12,
                    ),
                  ),
                  // Review queue: decide in one tap
                  if (j.pendingReview) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () => onAction('approve'),
                          icon: const Icon(Icons.check, size: 18),
                          label: const Text('Approve'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => onAction('reject'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.danger,
                            side: const BorderSide(color: AppColors.danger),
                          ),
                          icon: const Icon(Icons.close, size: 18),
                          label: const Text('Reject'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Actions for ${j.title}',
              onSelected: onAction,
              itemBuilder: (_) => [
                item('details', Icons.article_outlined, 'View details'),
                if (j.internal && !j.pendingReview && !j.rejected)
                  item('reject', Icons.report_outlined, 'Unpublish'),
                if (j.internal && j.rejected)
                  item('approve', Icons.check, 'Approve'),
                if (!j.pendingReview && !j.rejected)
                  j.open
                      ? item('close', Icons.gavel_outlined, 'Close job')
                      : item('open', Icons.restart_alt, 'Reopen job'),
                if (j.externalUrl != null)
                  item('source', Icons.open_in_new, 'View original'),
                // Imported jobs would be imported again: close them instead
                if (j.internal)
                  item(
                    'delete',
                    Icons.delete_outline,
                    'Delete',
                    color: AppColors.danger,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Everything in the post, so the admin can judge it. Pops "approve" or
/// "reject" when a review button is pressed.
class _JobDetailsDialog extends StatelessWidget {
  final AdminJob job;
  const _JobDetailsDialog({required this.job});

  @override
  Widget build(BuildContext context) {
    final j = job;
    Widget section(String title, Widget child) => Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          child,
        ],
      ),
    );

    return AlertDialog(
      title: Text(j.title),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${j.company} · ${j.location}',
                style: const TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _moderationTag(j),
                  if (j.type.isNotEmpty)
                    JobTag(j.type, icon: Icons.work_outline),
                  if (j.remote) const JobTag('Remote', icon: Icons.wifi),
                  if (j.salary.isNotEmpty)
                    JobTag(j.salary, icon: Icons.payments_outlined),
                ],
              ),
              if (j.recruiterEmail != null)
                section(
                  'Recruiter',
                  Text('${j.recruiterName} · ${j.recruiterEmail}'),
                ),
              section('Description', SelectableText(j.description)),
              if (j.requirements.isNotEmpty)
                section(
                  'Requirements',
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [for (final r in j.requirements) Text('• $r')],
                  ),
                ),
              if (j.skills.isNotEmpty)
                section('Skills', Text(j.skills.join(', '))),
              if (j.rejected && j.rejectionReason.isNotEmpty)
                section(
                  'Reason it was not approved',
                  Text(
                    j.rejectionReason,
                    style: const TextStyle(color: AppColors.danger),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
        if (j.internal && (j.pendingReview || !j.rejected))
          TextButton(
            onPressed: () => Navigator.of(context).pop('reject'),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: Text(j.pendingReview ? 'Reject' : 'Unpublish'),
          ),
        if (j.internal && (j.pendingReview || j.rejected))
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop('approve'),
            child: const Text('Approve'),
          ),
      ],
    );
  }
}

/// Asks why the job is refused (the recruiter reads it).
class _RejectDialog extends StatefulWidget {
  final String title;
  const _RejectDialog({required this.title});

  @override
  State<_RejectDialog> createState() => _RejectDialogState();
}

class _RejectDialogState extends State<_RejectDialog> {
  final _reason = TextEditingController();
  String? _error;

  static const _quickReasons = [
    'Looks like spam or a scam',
    'Not a real job offer',
    'Missing information (salary, tasks, location…)',
    'Inappropriate or discriminatory content',
  ];

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _reason.text.trim();
    if (text.length < 5) {
      setState(() => _error = 'Explain the reason (5 characters or more)');
      return;
    }
    Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Reject "${widget.title}"?'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Candidates won\'t see it. The recruiter reads your reason '
                'and can edit the job to send it again.',
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final r in _quickReasons)
                    ActionChip(
                      label: Text(r),
                      onPressed: () => setState(() {
                        _reason.text = r;
                        _error = null;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('reject-reason'),
                controller: _reason,
                maxLines: 3,
                maxLength: 500,
                decoration: InputDecoration(
                  labelText: 'Reason (sent to the recruiter)',
                  errorText: _error,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _submit,
          style: TextButton.styleFrom(foregroundColor: AppColors.danger),
          child: const Text('Reject job'),
        ),
      ],
    );
  }
}
