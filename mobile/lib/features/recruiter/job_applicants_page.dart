import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dio_client.dart';
import '../../core/format.dart';
import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../data/application_repository.dart';
import '../../models/application.dart';
import '../../models/candidate_profile.dart';
import '../../models/job.dart';
import '../../providers/job_providers.dart';
import '../../widgets/application_widgets.dart';
import '../../widgets/cv_widgets.dart';
import '../../widgets/job_widgets.dart';
import 'recruiter_actions.dart';
import 'recruiter_widgets.dart';

/// Recruiter: applicants of one job + open/close the job.
class JobApplicantsPage extends ConsumerWidget {
  final String jobId;
  const JobApplicantsPage({super.key, required this.jobId});

  Job? _findJob(WidgetRef ref) {
    final jobs = ref.watch(myJobsProvider).value ?? const <Job>[];
    for (final j in jobs) {
      if (j.id == jobId) return j;
    }
    return null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final job = _findJob(ref);
    final async = ref.watch(jobApplicantsProvider(jobId));

    final List<Widget> body;
    if (async.hasError && !async.hasValue) {
      body = [
        MessageBlock(
          icon: Icons.cloud_off_outlined,
          title: 'Could not load applicants',
          message: apiError(async.error!),
          actionLabel: 'Retry',
          onAction: () => ref.invalidate(jobApplicantsProvider(jobId)),
        ),
      ];
    } else if (!async.hasValue) {
      body = const [LoadingBlock()];
    } else if (async.value!.isEmpty) {
      body = const [
        MessageBlock(
          icon: Icons.people_outline,
          title: 'No applicants yet',
          message: 'Applications for this job will appear here.',
        ),
      ];
    } else {
      body = [
        for (final app in async.value!)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ApplicantCard(
              application: app,
              onTap: () => showApplicantDetails(context, app.id, jobId: jobId),
            ),
          ),
      ];
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(job?.title ?? 'Applicants'),
        actions: [
          if (job != null)
            IconButton(
              tooltip: 'Edit job',
              onPressed: () => context.go('/recruiter/jobs/${job.id}/edit'),
              icon: const Icon(Icons.edit_outlined),
            ),
          if (job != null)
            Padding(
              padding: EdgeInsets.only(right: context.pagePadding - 8),
              child: TextButton.icon(
                onPressed: () => toggleJobOpen(context, ref, job),
                style: TextButton.styleFrom(
                  foregroundColor: job.active
                      ? AppColors.danger
                      : AppColors.primary,
                ),
                icon: Icon(
                  job.active ? Icons.lock_outline : Icons.lock_open,
                  size: 18,
                ),
                label: Text(job.active ? 'Close job' : 'Reopen job'),
              ),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(jobApplicantsProvider(jobId).future),
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 24),
          children: [
            MaxWidthBox(
              maxWidth: 900,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (job != null) ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        JobStatusTag.of(job),
                        JobTag(job.location, icon: Icons.place_outlined),
                        JobTag(job.type, icon: Icons.work_outline),
                        Text(
                          '${job.applicants} active applicant'
                          '${job.applicants == 1 ? '' : 's'}',
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    if (job.pendingReview || job.rejected) ...[
                      _ReviewBanner(job: job),
                      const SizedBox(height: 20),
                    ],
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

/// One applicant (used on the job page, the Candidates tab and the
/// dashboard). [showJob]: also show which job they applied to.
class ApplicantCard extends StatelessWidget {
  final Application application;
  final VoidCallback onTap;
  final bool showJob;
  final bool quickActions;

  const ApplicantCard({
    super.key,
    required this.application,
    required this.onTap,
    this.showJob = false,
    this.quickActions = true,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: AppColors.primarySoft,
                child: Text(
                  application.candidateInitial,
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      application.candidateName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      application.candidateHeadline.isNotEmpty
                          ? application.candidateHeadline
                          : application.candidateEmail,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AppColors.muted),
                    ),
                    if (showJob && application.job != null) ...[
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          const Icon(
                            Icons.work_outline,
                            size: 14,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              application.job!.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (application.candidateSkills.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        application.candidateSkills.take(5).join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.subtle,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        StatusChip(application.status),
                        if (application.matchScore != null)
                          MatchBadge(application.matchScore!),
                        if (application.cv != null)
                          const JobTag('Resume', icon: Icons.attach_file),
                        Text(
                          'Applied ${formatDate(application.createdAt)}',
                          style: const TextStyle(
                            color: AppColors.subtle,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              quickActions
                  ? ApplicantQuickActions(application: application)
                  : const Icon(Icons.chevron_right, color: AppColors.subtle),
            ],
          ),
        ),
      ),
    );
  }
}

/// Applicant details: bottom sheet on mobile, dialog on tablet/desktop.
Future<void> showApplicantDetails(
  BuildContext context,
  String id, {
  String? jobId,
}) {
  final content = _ApplicantDetails(id: id, jobId: jobId);

  if (context.isMobile) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (_) => content,
    );
  }
  return showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600, maxHeight: 760),
        child: content,
      ),
    ),
  );
}

/// Candidate info, cover letter, timeline and the next-step buttons.
class _ApplicantDetails extends ConsumerStatefulWidget {
  final String id;
  final String? jobId;
  const _ApplicantDetails({required this.id, required this.jobId});

  @override
  ConsumerState<_ApplicantDetails> createState() => _ApplicantDetailsState();
}

class _ApplicantDetailsState extends ConsumerState<_ApplicantDetails> {
  final _note = TextEditingController();
  ApplicationStatus? _sending;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _move(Application app, ApplicationStatus status) async {
    setState(() => _sending = status);
    final ok = await moveApplication(
      context,
      ref,
      app,
      status,
      note: _note.text.trim(),
    );
    if (ok) _note.clear();
    if (mounted) setState(() => _sending = null);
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
        final next = detail.allowedTransitions;
        final forward = next
            .where((s) => s != ApplicationStatus.rejected)
            .toList();
        final canReject = next.contains(ApplicationStatus.rejected);

        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            24,
            context.isMobile ? 0 : 24,
            24,
            24 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: AppColors.primarySoft,
                    child: Text(
                      app.candidateInitial,
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 20,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          app.candidateName,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        SelectableText(
                          app.candidateEmail,
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: StatusChip(app.status),
              ),
              const SizedBox(height: 12),
              StatusProgress(app.status),
              if (app.matchScore != null) ...[
                const SizedBox(height: 22),
                Row(
                  children: [
                    Text(
                      'AI match',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(width: 10),
                    MatchBadge(app.matchScore!),
                  ],
                ),
                if (app.matchedSkills.isNotEmpty ||
                    app.missingSkills.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  MatchSkills(
                    matched: app.matchedSkills,
                    missing: app.missingSkills,
                    matchedTitle: 'Required skills the candidate has',
                    missingTitle: 'Missing skills',
                  ),
                ],
              ],
              const SizedBox(height: 22),
              Text('Resume', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              app.cv == null
                  ? const Text(
                      'No resume attached.',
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
              if (detail.profile != null) ...[
                const SizedBox(height: 22),
                _CandidateProfileView(profile: detail.profile!),
              ],
              const SizedBox(height: 22),
              Text(
                'Cover letter',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  app.coverLetter.isEmpty
                      ? 'No cover letter.'
                      : app.coverLetter,
                  style: TextStyle(
                    color: app.coverLetter.isEmpty
                        ? AppColors.subtle
                        : AppColors.ink,
                  ),
                ),
              ),
              if (next.isNotEmpty) ...[
                const SizedBox(height: 22),
                Text(
                  'Next step',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _note,
                  maxLength: 500,
                  decoration: const InputDecoration(
                    hintText: 'Note for the candidate (optional)',
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final s in forward)
                      ElevatedButton(
                        onPressed: _sending == null
                            ? () => _move(app, s)
                            : null,
                        child: _sending == s
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(s.actionLabel),
                      ),
                    if (canReject)
                      OutlinedButton(
                        onPressed: _sending == null
                            ? () => _move(app, ApplicationStatus.rejected)
                            : null,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.danger,
                          side: const BorderSide(color: AppColors.danger),
                        ),
                        child: Text(ApplicationStatus.rejected.actionLabel),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 24),
              Text('History', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 14),
              StatusTimeline(app.history),
            ],
          ),
        );
      },
    );
  }
}

/// Candidate profile as seen by the recruiter (headline, skills, experience…).
class _CandidateProfileView extends StatelessWidget {
  final CandidateProfile profile;
  const _CandidateProfileView({required this.profile});

  @override
  Widget build(BuildContext context) {
    final title = Theme.of(context).textTheme.titleMedium;
    const muted = TextStyle(color: AppColors.muted);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Profile', style: title),
        const SizedBox(height: 8),
        if (profile.headline.isNotEmpty)
          Text(
            profile.headline,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        if (profile.location.isNotEmpty || profile.phone.isNotEmpty)
          Wrap(
            spacing: 14,
            children: [
              if (profile.location.isNotEmpty)
                Text('📍 ${profile.location}', style: muted),
              if (profile.phone.isNotEmpty)
                SelectableText('📞 ${profile.phone}', style: muted),
            ],
          ),
        if (profile.about.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(profile.about),
        ],
        if (profile.skills.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final s in profile.skills)
                JobTag(
                  s,
                  background: AppColors.primarySoft,
                  foreground: AppColors.primary,
                ),
            ],
          ),
        ],
        if (profile.experience.isNotEmpty) ...[
          const SizedBox(height: 16),
          const Text(
            'Experience',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          for (final e in profile.experience)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    [e.title, if (e.company.isNotEmpty) e.company].join(' · '),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  if (e.period.isNotEmpty) Text(e.period, style: muted),
                  if (e.description.isNotEmpty) Text(e.description),
                ],
              ),
            ),
        ],
        if (profile.education.isNotEmpty) ...[
          const SizedBox(height: 10),
          const Text(
            'Education',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          for (final e in profile.education)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                [
                  e.school,
                  if (e.degree.isNotEmpty) e.degree,
                  if (e.period.isNotEmpty) e.period,
                ].join(' · '),
              ),
            ),
        ],
      ],
    );
  }
}

/// Anti-spam review: why candidates can't see this job yet.
class _ReviewBanner extends StatelessWidget {
  final Job job;
  const _ReviewBanner({required this.job});

  @override
  Widget build(BuildContext context) {
    final rejected = job.rejected;
    final color = rejected ? AppColors.danger : AppColors.warning;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: rejected ? const Color(0xFFFDECEC) : AppColors.warningSoft,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            rejected ? Icons.report_outlined : Icons.hourglass_top,
            color: color,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  rejected
                      ? 'Not approved by the JobMatch team'
                      : 'Waiting for review',
                  style: TextStyle(fontWeight: FontWeight.w700, color: color),
                ),
                const SizedBox(height: 4),
                Text(
                  rejected
                      ? '${job.rejectionReason.isEmpty ? 'This job does not follow our rules.' : 'Reason: ${job.rejectionReason}'}\n'
                            'Edit the job to send it for review again.'
                      : 'Our team checks every new job to keep JobMatch free of '
                            'spam. Candidates will see it once it is approved.',
                  style: const TextStyle(color: AppColors.ink),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
