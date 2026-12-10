import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dio_client.dart';
import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../core/toast.dart';
import '../../data/profile_repository.dart';
import '../../models/career_insights.dart';
import '../../providers/job_providers.dart';
import '../../providers/profile_provider.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/application_widgets.dart';
import '../recruiter/recruiter_widgets.dart';
import 'candidate_nav.dart';

/// "Improve my profile": AI advice computed from the open jobs.
class CareerInsightsPage extends ConsumerWidget {
  const CareerInsightsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(careerInsightsProvider);
    final data = async.value;

    final Widget content;
    if (async.hasError && data == null) {
      content = MessageBlock(
        icon: Icons.cloud_off_outlined,
        title: 'Could not analyse your profile',
        message: apiError(async.error!),
        actionLabel: 'Retry',
        onAction: () => ref.invalidate(careerInsightsProvider),
      );
    } else if (data == null) {
      content = const _Analysing();
    } else {
      content = _Content(insights: data);
    }

    return AppShell(
      selectedIndex: CandidateTab.profile,
      destinations: candidateDestinations,
      onNavigate: onCandidateNavigate,
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(careerInsightsProvider.future),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: 28),
          child: MaxWidthBox(
            maxWidth: 900,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => context.go('/candidate/profile'),
                    icon: const Icon(Icons.arrow_back, size: 18),
                    label: const Text('Back to my profile'),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Improve my profile',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  data == null || data.jobsAnalysed == 0
                      ? 'AI advice based on the jobs open right now.'
                      : 'AI advice based on the ${data.jobsAnalysed} jobs open right now.',
                  style: const TextStyle(color: AppColors.muted),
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

class _Analysing extends StatelessWidget {
  const _Analysing();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text(
            'Comparing your profile with the job market…',
            style: TextStyle(color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

class _Content extends ConsumerWidget {
  final CareerInsights insights;
  const _Content({required this.insights});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i = insights;

    if (!i.enoughProfile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MessageBlock(
            icon: Icons.auto_awesome_outlined,
            title: 'Tell us about you first',
            message:
                'Add your skills (or upload your CV) and we will show '
                'which skills the job market asks you for.',
            actionLabel: 'Complete my profile',
            onAction: () => context.go('/candidate/profile'),
          ),
          if (i.todo.isNotEmpty) ...[
            const SizedBox(height: 20),
            _QuickWins(tips: i.todo),
          ],
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatsGrid(
          stats: [
            StatItem(
              Icons.work_outline,
              'Jobs that fit you',
              '${i.relevantJobs}',
            ),
            StatItem(
              Icons.percent,
              'Average match',
              i.averageScore == null ? '–' : '${i.averageScore}%',
            ),
            StatItem(
              Icons.star_outline,
              'Strong matches (70%+)',
              '${i.strongMatches}',
              color: AppColors.success,
            ),
            StatItem(
              Icons.lightbulb_outline,
              'Skills to learn',
              '${i.skillGaps.length}',
              color: AppColors.warning,
            ),
          ],
        ),
        const SizedBox(height: 28),
        Text(
          'Skills to learn next',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 4),
        const Text(
          'For each skill, the AI computes your match again as if you had '
          'it: the gain below is measured, not guessed.',
          style: TextStyle(color: AppColors.muted),
        ),
        const SizedBox(height: 12),
        if (i.skillGaps.isEmpty)
          const MessageBlock(
            icon: Icons.emoji_events_outlined,
            title: 'You already have what these jobs ask for',
            message: 'No missing skill found in the jobs that fit you.',
          )
        else
          for (final gap in i.skillGaps)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _SkillGapCard(gap: gap, relevantJobs: i.relevantJobs),
            ),
        if (i.strengths.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Your strengths', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          const Text(
            'Skills you have that employers ask for most.',
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in i.strengths)
                Chip(
                  avatar: const Icon(
                    Icons.check_circle,
                    size: 18,
                    color: AppColors.success,
                  ),
                  label: Text(
                    '${s.skill} · ${s.jobs} job${s.jobs == 1 ? '' : 's'}',
                  ),
                ),
            ],
          ),
        ],
        if (i.todo.isNotEmpty) ...[
          const SizedBox(height: 28),
          _QuickWins(tips: i.todo),
        ],
      ],
    );
  }
}

/// One skill to learn: reach (share meter), measured gain, examples.
class _SkillGapCard extends ConsumerStatefulWidget {
  final SkillGap gap;
  final int relevantJobs;

  const _SkillGapCard({required this.gap, required this.relevantJobs});

  @override
  ConsumerState<_SkillGapCard> createState() => _SkillGapCardState();
}

class _SkillGapCardState extends ConsumerState<_SkillGapCard> {
  bool _saving = false;

  /// "I already know it": the AI only knew the profile, add it there.
  Future<void> _addToProfile() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      final repo = ref.read(profileRepositoryProvider);
      final profile = await repo.getMine();
      await repo.saveSkills([...profile.skills, widget.gap.skill]);
      showToast(
        messenger,
        '${widget.gap.skill} added to your skills',
        type: ToastType.success,
      );
      // New skills = new scores everywhere
      ref.invalidate(myProfileProvider);
      ref.invalidate(careerInsightsProvider);
      ref.invalidate(recommendationsProvider);
    } catch (e) {
      showToast(messenger, apiError(e), type: ToastType.error);
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.gap;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    g.skill,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (g.averageGain > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.successSoft,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '+${g.averageGain} pts',
                      style: const TextStyle(
                        color: AppColors.success,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Asked by ${g.jobs} of the ${widget.relevantJobs} jobs that fit you',
              style: const TextStyle(color: AppColors.ink),
            ),
            const SizedBox(height: 6),
            // Share of the fitting jobs asking for it (single meter)
            Tooltip(
              message: '${g.share}% of the jobs that fit you',
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: g.share / 100,
                  minHeight: 8,
                  color: AppColors.primary,
                  backgroundColor: AppColors.divider,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              g.averageGain > 0
                  ? 'Your match on these jobs would go up by ${g.averageGain} points on average.'
                  : 'Small effect on your match score.',
              style: const TextStyle(color: AppColors.muted),
            ),
            if (g.newStrongMatches > 0) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.star, size: 18, color: AppColors.success),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${g.newStrongMatches} more strong match${g.newStrongMatches == 1 ? '' : 'es'} (70%+)',
                      style: const TextStyle(
                        color: AppColors.success,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (g.exampleJobs.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'e.g. ${g.exampleJobs.join(' · ')}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.subtle, fontSize: 13),
              ),
            ],
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _saving ? null : _addToProfile,
                icon: _saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add, size: 18),
                label: Text('I know ${g.skill} — add it to my profile'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Profile items still missing, with what to write.
class _QuickWins extends StatelessWidget {
  final List<ProfileTip> tips;
  const _QuickWins({required this.tips});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Quick wins on your profile',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            for (final t in tips)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.radio_button_unchecked,
                      size: 18,
                      color: AppColors.warning,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.label,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            t.tip,
                            style: const TextStyle(color: AppColors.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () => context.go('/candidate/profile'),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Edit my profile'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
