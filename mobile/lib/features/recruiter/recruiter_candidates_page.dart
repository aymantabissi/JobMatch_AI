import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dio_client.dart';
import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../models/application.dart';
import '../../models/job.dart';
import '../../providers/job_providers.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/application_widgets.dart';
import 'job_applicants_page.dart';
import 'recruiter_nav.dart';

/// Recruiter "Candidates" tab: applicants of ALL my jobs, best match first,
/// filtered by status and job, with quick actions on each card.
class RecruiterCandidatesPage extends ConsumerStatefulWidget {
  /// Pre-selected status (e.g. from the dashboard pipeline).
  final ApplicationStatus? initialStatus;

  const RecruiterCandidatesPage({super.key, this.initialStatus});

  @override
  ConsumerState<RecruiterCandidatesPage> createState() =>
      _RecruiterCandidatesPageState();
}

class _RecruiterCandidatesPageState
    extends ConsumerState<RecruiterCandidatesPage> {
  late ApplicationStatus? _status = widget.initialStatus;
  String? _jobId;

  static const _statuses = [
    ApplicationStatus.submitted,
    ApplicationStatus.inReview,
    ApplicationStatus.shortlisted,
    ApplicationStatus.interview,
    ApplicationStatus.offer,
    ApplicationStatus.hired,
    ApplicationStatus.rejected,
  ];

  ApplicantFilter get _filter => (status: _status, jobId: _jobId);

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(recruiterApplicationsProvider(_filter));
    final jobs = ref.watch(myJobsProvider).value ?? const <Job>[];
    final apps = async.value ?? const <Application>[];

    final List<Widget> body;
    if (async.hasError && !async.hasValue) {
      body = [
        MessageBlock(
          icon: Icons.cloud_off_outlined,
          title: 'Could not load candidates',
          message: apiError(async.error!),
          actionLabel: 'Retry',
          onAction: () => ref.invalidate(recruiterApplicationsProvider(_filter)),
        ),
      ];
    } else if (!async.hasValue) {
      body = const [LoadingBlock()];
    } else if (apps.isEmpty) {
      body = [
        MessageBlock(
          icon: Icons.people_outline,
          title: 'No candidates here',
          message: _status == null && _jobId == null
              ? 'Applications to your jobs will appear here.'
              : 'No candidate matches these filters.',
          actionLabel: _status == null && _jobId == null ? null : 'Clear filters',
          onAction: () => setState(() {
            _status = null;
            _jobId = null;
          }),
        ),
      ];
    } else {
      body = [
        for (final app in apps)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ApplicantCard(
              application: app,
              showJob: _jobId == null,
              onTap: () => showApplicantDetails(context, app.id, jobId: app.jobId),
            ),
          ),
      ];
    }

    return AppShell(
      selectedIndex: RecruiterTab.candidates,
      headerAction: const PostJobButton(),
      destinations: recruiterDestinations,
      onNavigate: onRecruiterNavigate,
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(recruiterApplicationsProvider(_filter).future),
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 28),
          children: [
            MaxWidthBox(
              maxWidth: 900,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Candidates',
                      style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 4),
                  Text(
                    async.hasValue
                        ? '${apps.length} candidate${apps.length == 1 ? '' : 's'}'
                            ' · best AI match first'
                        : 'Applicants of all your jobs',
                    style: const TextStyle(color: AppColors.muted),
                  ),
                  const SizedBox(height: 20),
                  // Job filter
                  DropdownButtonFormField<String?>(
                    // New key when the filter is cleared, to reset the field
                    key: ValueKey(_jobId),
                    initialValue: _jobId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.work_outline, size: 20),
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('All jobs'),
                      ),
                      for (final j in jobs)
                        DropdownMenuItem(
                          value: j.id,
                          child: Text(
                            j.active ? j.title : '${j.title} (closed)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() => _jobId = v),
                  ),
                  const SizedBox(height: 12),
                  // Status filter
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ChoiceChip(
                          label: const Text('All active'),
                          selected: _status == null,
                          onSelected: (_) => setState(() => _status = null),
                        ),
                        for (final s in _statuses) ...[
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: Text(s.label),
                            selected: _status == s,
                            onSelected: (_) => setState(() => _status = s),
                          ),
                        ],
                      ],
                    ),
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
