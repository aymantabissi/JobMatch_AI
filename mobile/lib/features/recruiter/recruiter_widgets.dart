import 'package:material_ui/material_ui.dart';

import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../models/application.dart';
import '../../models/job.dart';
import '../../widgets/application_widgets.dart';
import '../../widgets/job_widgets.dart';
import 'recruiter_actions.dart';

// Widgets shared by the recruiter dashboard and the Jobs tab.

class StatItem {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const StatItem(
    this.icon,
    this.label,
    this.value, {
    this.color = AppColors.primary,
  });
}

/// Number cards: 4 per row on desktop, 2 on smaller screens.
class StatsGrid extends StatelessWidget {
  final List<StatItem> stats;
  const StatsGrid({super.key, required this.stats});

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
                        Icon(s.icon, color: s.color),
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

/// Hiring pipeline: how many applications are at each step.
class PipelineCard extends StatelessWidget {
  final Map<ApplicationStatus, int> counts;
  final ValueChanged<ApplicationStatus>? onTap;

  const PipelineCard({super.key, required this.counts, this.onTap});

  static const _steps = [
    ApplicationStatus.submitted,
    ApplicationStatus.inReview,
    ApplicationStatus.shortlisted,
    ApplicationStatus.interview,
    ApplicationStatus.offer,
    ApplicationStatus.hired,
    ApplicationStatus.rejected,
  ];

  @override
  Widget build(BuildContext context) {
    final total = _steps.fold<int>(0, (sum, s) => sum + (counts[s] ?? 0));

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Hiring pipeline',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 14),
            // Stacked bar
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 12,
                child: total == 0
                    ? Container(color: AppColors.divider)
                    : Row(
                        children: [
                          for (final s in _steps)
                            if ((counts[s] ?? 0) > 0)
                              Expanded(
                                flex: counts[s]!,
                                child: Container(color: statusStyle(s).$2),
                              ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in _steps)
                  ActionChip(
                    onPressed: onTap == null ? null : () => onTap!(s),
                    avatar: CircleAvatar(
                      radius: 5,
                      backgroundColor: statusStyle(s).$2,
                    ),
                    label: Text('${s.label}: ${counts[s] ?? 0}'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class JobStatusTag extends StatelessWidget {
  final bool active;
  final bool blockedByAdmin; // closed by the JobMatch team
  final String moderation; // pending, approved, rejected
  const JobStatusTag(
    this.active, {
    super.key,
    this.blockedByAdmin = false,
    this.moderation = 'approved',
  });

  /// Status of a job post, review first (it decides if candidates see it).
  factory JobStatusTag.of(Job job, {Key? key}) => JobStatusTag(
    job.active,
    key: key,
    blockedByAdmin: job.blockedByAdmin,
    moderation: job.moderation,
  );

  @override
  Widget build(BuildContext context) {
    if (moderation == 'pending') {
      return const JobTag(
        'In review',
        icon: Icons.hourglass_top,
        background: AppColors.warningSoft,
        foreground: AppColors.warning,
      );
    }
    if (moderation == 'rejected') {
      return const JobTag(
        'Not approved',
        icon: Icons.report_outlined,
        background: Color(0xFFFDECEC),
        foreground: AppColors.danger,
      );
    }
    if (active) {
      return const JobTag(
        'Open',
        icon: Icons.circle,
        background: AppColors.successSoft,
        foreground: AppColors.success,
      );
    }
    return blockedByAdmin
        ? const JobTag(
            'Closed by JobMatch',
            icon: Icons.gavel_outlined,
            background: AppColors.warningSoft,
            foreground: AppColors.warning,
          )
        : const JobTag('Closed', icon: Icons.circle_outlined);
  }
}

/// Job posts: table on tablet/desktop, cards on mobile. Each row has the
/// actions menu (applicants, edit, duplicate, close/reopen).
class JobPostList extends StatelessWidget {
  final List<Job> jobs;
  final ValueChanged<Job> onTap;

  const JobPostList({super.key, required this.jobs, required this.onTap});

  @override
  Widget build(BuildContext context) {
    if (context.isMobile) {
      return Column(
        children: [
          for (final job in jobs)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _JobPostCard(job: job, onTap: () => onTap(job)),
            ),
        ],
      );
    }
    return _JobPostTable(jobs: jobs, onTap: onTap);
  }
}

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
        padding: EdgeInsets.fromLTRB(
          20,
          isHeader ? 12 : 8,
          8,
          isHeader ? 12 : 8,
        ),
        child: Row(
          children: [
            Expanded(flex: 5, child: cells[0]),
            Expanded(flex: 3, child: cells[1]),
            Expanded(flex: 2, child: cells[2]),
            Expanded(flex: 2, child: cells[3]),
            SizedBox(width: 48, child: cells[4]),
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
            child: row(isHeader: true, const [
              Text('JOB TITLE', style: header),
              Text('LOCATION', style: header),
              Text('APPLICANTS', style: header),
              Text('STATUS', style: header),
              SizedBox(),
            ]),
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
                            style: const TextStyle(fontWeight: FontWeight.w700),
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
                  child: JobStatusTag.of(job),
                ),
                JobActionsMenu(job: job),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}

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
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 16),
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
                  JobActionsMenu(job: job),
                ],
              ),
              const SizedBox(height: 10),
              const Divider(),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Row(
                  children: [
                    JobStatusTag.of(job),
                    const SizedBox(width: 10),
                    const Icon(
                      Icons.people_outline,
                      size: 18,
                      color: AppColors.muted,
                    ),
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
              ),
            ],
          ),
        ),
      ),
    );
  }
}
