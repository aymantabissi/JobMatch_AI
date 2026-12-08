import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dio_client.dart';
import '../../core/format.dart';
import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../core/toast.dart';
import '../../data/application_repository.dart';
import '../../models/application.dart';
import '../../providers/job_providers.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/application_widgets.dart';
import '../../widgets/cv_widgets.dart';
import '../../widgets/job_widgets.dart';
import 'candidate_nav.dart';

/// Candidate: "Applications" tab (active / archived) with status tracking.
class MyApplicationsPage extends ConsumerStatefulWidget {
  const MyApplicationsPage({super.key});

  @override
  ConsumerState<MyApplicationsPage> createState() => _MyApplicationsPageState();
}

class _MyApplicationsPageState extends ConsumerState<MyApplicationsPage> {
  bool _archived = false;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(myApplicationsProvider);
    final all = async.value ?? const <Application>[];
    final active = all.where((a) => a.status.isActive).toList();
    final archived = all.where((a) => a.status.isFinal).toList();
    final shown = _archived ? archived : active;

    final List<Widget> body;
    if (async.hasError && !async.hasValue) {
      body = [
        MessageBlock(
          icon: Icons.cloud_off_outlined,
          title: 'Could not load your applications',
          message: apiError(async.error!),
          actionLabel: 'Retry',
          onAction: () => ref.invalidate(myApplicationsProvider),
        ),
      ];
    } else if (!async.hasValue) {
      body = const [LoadingBlock()];
    } else if (shown.isEmpty) {
      body = [
        MessageBlock(
          icon: Icons.description_outlined,
          title: _archived ? 'Nothing archived' : 'No active applications',
          message: _archived
              ? 'Hired, rejected and withdrawn applications appear here.'
              : 'Jobs you apply to will appear here so you can track them.',
          actionLabel: _archived ? null : 'Find jobs',
          onAction: _archived
              ? null
              : () => onCandidateNavigate(context, CandidateTab.findJobs),
        ),
      ];
    } else {
      body = [
        for (final app in shown)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _ApplicationCard(
              application: app,
              onTap: () => showApplicationDetails(context, app.id),
            ),
          ),
      ];
    }

    return AppShell(
      selectedIndex: CandidateTab.applications,
      destinations: candidateDestinations,
      onNavigate: onCandidateNavigate,
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(myApplicationsProvider.future),
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 24),
          children: [
            MaxWidthBox(
              maxWidth: 820,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'My applications',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: Text('Active (${active.length})'),
                        selected: !_archived,
                        onSelected: (_) => setState(() => _archived = false),
                      ),
                      ChoiceChip(
                        label: Text('Archived (${archived.length})'),
                        selected: _archived,
                        onSelected: (_) => setState(() => _archived = true),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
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

class _ApplicationCard extends StatelessWidget {
  final Application application;
  final VoidCallback onTap;

  const _ApplicationCard({required this.application, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final job = application.job;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (job != null) ...[
                    CompanyAvatar(job, size: 44),
                    const SizedBox(width: 14),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          job?.title ?? 'Job removed',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        if (job != null)
                          Text(
                            '${job.company} · ${job.location}',
                            style: const TextStyle(color: AppColors.muted),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.chevron_right, color: AppColors.subtle),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  StatusChip(application.status),
                  Text(
                    'Applied ${formatDate(application.createdAt)}',
                    style: const TextStyle(
                      color: AppColors.subtle,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              StatusProgress(application.status),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet (mobile) or dialog (web) with timeline + withdraw.
Future<void> showApplicationDetails(BuildContext context, String id) {
  if (context.isMobile) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (_) => _ApplicationDetails(id: id),
    );
  }
  return showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 720),
        child: _ApplicationDetails(id: id),
      ),
    ),
  );
}

class _ApplicationDetails extends ConsumerStatefulWidget {
  final String id;
  const _ApplicationDetails({required this.id});

  @override
  ConsumerState<_ApplicationDetails> createState() =>
      _ApplicationDetailsState();
}

class _ApplicationDetailsState extends ConsumerState<_ApplicationDetails> {
  bool _withdrawing = false;

  Future<void> _withdraw(Application app) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Withdraw application?'),
        content: Text(
          'The employer will no longer see your application for '
          '"${app.job?.title ?? 'this job'}". You can apply again later '
          'while the job is open.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Withdraw'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _withdrawing = true);

    try {
      await ref.read(applicationRepositoryProvider).withdraw(app.id);
      ref.invalidate(myApplicationsProvider);
      ref.invalidate(applicationDetailProvider(app.id));
      ref.invalidate(jobSearchProvider);
      ref.invalidate(recommendationsProvider);
      navigator.pop();
      showToast(messenger, 'Application withdrawn', type: ToastType.info);
    } catch (e) {
      if (mounted) setState(() => _withdrawing = false);
      showToast(messenger, apiError(e), type: ToastType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(applicationDetailProvider(widget.id));

    return async.when(
      loading: () => const SizedBox(height: 240, child: LoadingBlock()),
      error: (e, _) => Padding(
        padding: const EdgeInsets.all(24),
        child: MessageBlock(
          icon: Icons.cloud_off_outlined,
          title: 'Could not load this application',
          message: apiError(e),
          actionLabel: 'Retry',
          onAction: () => ref.invalidate(applicationDetailProvider(widget.id)),
        ),
      ),
      data: (detail) {
        final app = detail.application;
        final job = app.job;

        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(24, context.isMobile ? 0 : 24, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  if (job != null) ...[
                    CompanyAvatar(job, size: 48),
                    const SizedBox(width: 14),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          job?.title ?? 'Job removed',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        if (job != null)
                          Text(
                            '${job.company} · ${job.location}',
                            style: const TextStyle(color: AppColors.muted),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Align(
                alignment: Alignment.centerLeft,
                child: StatusChip(app.status),
              ),
              const SizedBox(height: 12),
              StatusProgress(app.status),
              const SizedBox(height: 20),
              Text(
                'Resume sent',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              app.cv == null
                  ? const Text(
                      'No resume was attached to this application.',
                      style: TextStyle(color: AppColors.subtle),
                    )
                  : CvTile(
                      cv: app.cv!,
                      onView: () => openCv(
                        context,
                        () => ref
                            .read(applicationRepositoryProvider)
                            .cvLink(app.id),
                      ),
                    ),
              const SizedBox(height: 24),
              Text('History', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 14),
              StatusTimeline(app.history),
              if (app.coverLetter.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'Your cover letter',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(app.coverLetter),
                ),
              ],
              if (app.status.isActive) ...[
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  onPressed: _withdrawing ? null : () => _withdraw(app),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    side: const BorderSide(color: AppColors.danger),
                  ),
                  icon: const Icon(Icons.undo, size: 20),
                  label: const Text('Withdraw application'),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
