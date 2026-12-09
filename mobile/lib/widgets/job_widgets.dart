import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../models/job.dart';

/// Small rounded tag (salary, job type...).
class JobTag extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color background;
  final Color foreground;

  const JobTag(
    this.label, {
    super.key,
    this.icon,
    this.background = AppColors.background,
    this.foreground = AppColors.muted,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: foreground),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: foreground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class MatchBadge extends StatelessWidget {
  final int score;
  const MatchBadge(this.score, {super.key});

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = score >= 80
        ? (AppColors.successSoft, AppColors.success)
        : score >= 60
            ? (AppColors.warningSoft, AppColors.warning)
            : (AppColors.background, AppColors.muted);

    return JobTag(
      '$score% match',
      icon: Icons.auto_awesome,
      background: bg,
      foreground: fg,
    );
  }
}

class CompanyAvatar extends StatelessWidget {
  final Job job;
  final double size;
  const CompanyAvatar(this.job, {super.key, this.size = 44});

  @override
  Widget build(BuildContext context) {
    final initial = Text(
      job.companyInitial,
      style: TextStyle(
        color: AppColors.primary,
        fontWeight: FontWeight.w800,
        fontSize: size * 0.42,
      ),
    );

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(size * 0.22),
      ),
      // Imported jobs often have a logo; fall back to the initial letter
      child: job.companyLogo.isEmpty
          ? initial
          : Image.network(
              job.companyLogo,
              width: size,
              height: size,
              fit: BoxFit.cover,
              // Web: show external logos with an <img> tag. Sites like
              // Remotive don't send CORS headers, so Flutter's own image
              // download would be blocked (and fill the console with errors).
              webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
              errorBuilder: (_, _, _) => initial,
            ),
    );
  }
}

/// Job card in the results list.
class JobCard extends StatelessWidget {
  final Job job;
  final bool selected;
  final bool saved;
  final bool applied;
  final VoidCallback onTap;
  final VoidCallback onToggleSave;

  /// Extra text after the posted date, e.g. "Saved 2 days ago".
  final String? note;

  const JobCard({
    super.key,
    required this.job,
    required this.onTap,
    required this.onToggleSave,
    this.selected = false,
    this.saved = false,
    this.applied = false,
    this.note,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.divider,
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (job.postedDaysAgo <= 1)
                          const Padding(
                            padding: EdgeInsets.only(bottom: 4),
                            child: Text(
                              'New',
                              style: TextStyle(
                                color: AppColors.danger,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        Text(
                          job.title,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          job.company,
                          style: const TextStyle(color: AppColors.ink),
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
                  IconButton(
                    tooltip: saved ? 'Remove from saved' : 'Save job',
                    onPressed: onToggleSave,
                    icon: Icon(
                      saved ? Icons.bookmark : Icons.bookmark_border,
                      color: saved ? AppColors.primary : AppColors.muted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (!job.active)
                    const JobTag(
                      'No longer accepting',
                      icon: Icons.lock_outline,
                      background: Color(0xFFFDECEC),
                      foreground: AppColors.danger,
                    ),
                  if (applied)
                    const JobTag(
                      'Applied',
                      icon: Icons.check_circle,
                      background: AppColors.primarySoft,
                      foreground: AppColors.primary,
                    ),
                  if (job.matchScore != null) MatchBadge(job.matchScore!),
                  if (job.salary.isNotEmpty)
                    JobTag(job.salary, icon: Icons.payments_outlined),
                  JobTag(job.type, icon: Icons.work_outline),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (job.isExternal) ...[
                    const Icon(Icons.open_in_new,
                        size: 14, color: AppColors.muted),
                    const SizedBox(width: 4),
                    Text(
                      'via ${job.sourceLabel}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Text(' · ',
                        style: TextStyle(color: AppColors.subtle)),
                  ] else if (job.easyApply) ...[
                    const Icon(Icons.send_rounded,
                        size: 14, color: AppColors.primary),
                    const SizedBox(width: 4),
                    const Text(
                      'Easily apply',
                      style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                    ),
                    const Text(' · ',
                        style: TextStyle(color: AppColors.subtle)),
                  ],
                  Text(
                    job.postedLabel,
                    style:
                        const TextStyle(fontSize: 12.5, color: AppColors.subtle),
                  ),
                  if (note != null)
                    Text(
                      ' · $note',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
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

/// Full job description (desktop side panel or mobile page).
class JobDetails extends StatelessWidget {
  final Job job;
  final bool saved;
  final bool applied;
  final VoidCallback onApply;
  final VoidCallback onToggleSave;

  /// Shown instead of "Apply" when [applied] is true.
  final VoidCallback? onViewApplication;

  const JobDetails({
    super.key,
    required this.job,
    required this.saved,
    required this.onApply,
    required this.onToggleSave,
    this.applied = false,
    this.onViewApplication,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CompanyAvatar(job, size: 52),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(job.title, style: text.titleLarge),
                  const SizedBox(height: 4),
                  Text(
                    job.company,
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    job.remote ? '${job.location} · Remote' : job.location,
                    style: const TextStyle(color: AppColors.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (job.salary.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            job.salary,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: job.isExternal
                  // Imported job: apply on the original website
                  ? ElevatedButton.icon(
                      onPressed: onApply,
                      icon: const Icon(Icons.open_in_new, size: 18),
                      label: Text('Apply on ${job.sourceLabel}'),
                    )
                  : applied
                      ? OutlinedButton.icon(
                          onPressed: onViewApplication,
                          icon: const Icon(Icons.check_circle, size: 20),
                          label: const Text('Applied · View status'),
                        )
                      : ElevatedButton(
                          onPressed: job.active ? onApply : null,
                          child: Text(
                            job.active ? 'Apply now' : 'No longer accepting',
                          ),
                        ),
            ),
            const SizedBox(width: 10),
            OutlinedButton(
              onPressed: onToggleSave,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              child: Icon(saved ? Icons.bookmark : Icons.bookmark_border),
            ),
          ],
        ),
        if (job.isExternal) ...[
          const SizedBox(height: 12),
          // Attribution + link back (required by the job API terms)
          Row(
            children: [
              const Icon(Icons.info_outline, size: 16, color: AppColors.subtle),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Source: ${job.sourceLabel}. You will apply on the '
                  'original job page.',
                  style: const TextStyle(color: AppColors.subtle, fontSize: 12.5),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 24),
        const Divider(),
        const SizedBox(height: 20),
        if (job.matchScore != null) ...[
          _MatchExplanation(job: job),
          const SizedBox(height: 24),
        ],
        Text('Job details', style: text.titleMedium),
        const SizedBox(height: 12),
        if (job.salary.isNotEmpty)
          _DetailRow(Icons.payments_outlined, 'Pay', job.salary),
        _DetailRow(Icons.work_outline, 'Job type', job.type),
        _DetailRow(
          Icons.place_outlined,
          'Location',
          job.remote ? '${job.location} (remote possible)' : job.location,
        ),
        const SizedBox(height: 8),
        const Divider(),
        const SizedBox(height: 20),
        Text('Full job description', style: text.titleMedium),
        const SizedBox(height: 10),
        Text(job.description, style: text.bodyLarge),
        const SizedBox(height: 20),
        if (job.requirements.isNotEmpty) ...[
          Text('Requirements', style: text.titleMedium),
          const SizedBox(height: 10),
        ],
        for (final r in job.requirements)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 10, right: 10),
                  child: CircleAvatar(
                    radius: 2.5,
                    backgroundColor: AppColors.ink,
                  ),
                ),
                Expanded(child: Text(r, style: text.bodyLarge)),
              ],
            ),
          ),
        const SizedBox(height: 12),
        Text(job.postedLabel, style: text.bodySmall),
      ],
    );
  }
}

class _MatchExplanation extends StatelessWidget {
  final Job job;
  const _MatchExplanation({required this.job});

  @override
  Widget build(BuildContext context) {
    final score = job.matchScore!;
    final color = score >= 80
        ? AppColors.success
        : score >= 60
            ? AppColors.warning
            : AppColors.primary;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 52,
                height: 52,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: score / 100,
                        strokeWidth: 5,
                        backgroundColor: Colors.white,
                        color: color,
                      ),
                    ),
                    Text(
                      '$score%',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Your AI match',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Skills, experience and location compared with this '
                      'job.',
                      style: TextStyle(color: AppColors.muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (job.matchedSkills.isNotEmpty || job.missingSkills.isNotEmpty) ...[
            const SizedBox(height: 14),
            MatchSkills(
              matched: job.matchedSkills,
              missing: job.missingSkills,
            ),
          ],
        ],
      ),
    );
  }
}

/// "Skills you have" (green) and "Skills to learn" (grey) for one job.
class MatchSkills extends StatelessWidget {
  final List<String> matched;
  final List<String> missing;
  final String matchedTitle;
  final String missingTitle;

  const MatchSkills({
    super.key,
    required this.matched,
    required this.missing,
    this.matchedTitle = 'Skills you have',
    this.missingTitle = 'Skills to learn',
  });

  Widget _group(String title, List<String> skills, bool ok) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$title (${skills.length})',
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final s in skills)
              JobTag(
                s,
                icon: ok ? Icons.check : Icons.add,
                background: ok ? AppColors.successSoft : AppColors.surface,
                foreground: ok ? AppColors.success : AppColors.muted,
              ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (matched.isNotEmpty) _group(matchedTitle, matched, true),
        if (matched.isNotEmpty && missing.isNotEmpty)
          const SizedBox(height: 12),
        if (missing.isNotEmpty) _group(missingTitle, missing, false),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _DetailRow(this.icon, this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.muted),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(value, style: const TextStyle(color: AppColors.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
