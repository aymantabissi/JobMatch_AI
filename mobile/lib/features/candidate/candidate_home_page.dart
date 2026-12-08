import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dio_client.dart';
import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../models/job.dart';
import '../../providers/auth_provider.dart';
import '../../providers/job_providers.dart';
import '../../providers/saved_jobs_provider.dart';
import '../../widgets/app_logo.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/application_widgets.dart';
import '../../widgets/job_search_bar.dart';
import '../../widgets/job_widgets.dart';
import '../../widgets/recommendations_section.dart';
import 'candidate_nav.dart';
import 'job_actions.dart';
import 'job_details_page.dart';

enum _Sort { recent, match }

/// Job search page.
/// - logged-in candidate: /candidate (tabs, applied badges, apply in app)
/// - visitor: public /jobs page (same list, sign-in header)
class CandidateHomePage extends ConsumerStatefulWidget {
  final String initialWhat;
  final String initialWhere;

  const CandidateHomePage({
    super.key,
    this.initialWhat = '',
    this.initialWhere = '',
  });

  @override
  ConsumerState<CandidateHomePage> createState() => _CandidateHomePageState();
}

class _CandidateHomePageState extends ConsumerState<CandidateHomePage> {
  late String _what = widget.initialWhat;
  late String _where = widget.initialWhere;
  bool _remoteOnly = false;
  bool _easyApplyOnly = false;
  String? _type;
  // null = automatic: "Best match" when scores exist, else "Most recent"
  _Sort? _sortChoice;
  String? _selectedId;

  static const _types = ['Full-time', 'Part-time', 'Internship'];

  JobQuery get _query => (what: _what, where: _where);

  /// Text search runs on the server; chips filter + sort locally.
  List<Job> _filter(List<Job> jobs, _Sort sort) {
    final list = jobs.where((job) {
      if (_easyApplyOnly && job.isExternal) return false;
      if (_remoteOnly && !job.remote) return false;
      if (_type != null && job.type != _type) return false;
      return true;
    }).toList();

    list.sort(
      (a, b) => sort == _Sort.match
          ? (b.matchScore ?? -1).compareTo(a.matchScore ?? -1)
          : a.postedDaysAgo.compareTo(b.postedDaysAgo),
    );
    return list;
  }

  void _openOnMobile(Job job) => JobDetailsPage.open(context, job);

  /// Header for visitors (public /jobs page)
  PreferredSizeWidget _publicAppBar() {
    return AppBar(
      toolbarHeight: 64,
      automaticallyImplyLeading: false,
      titleSpacing: context.pagePadding,
      title: AppLogo(size: 20, onTap: () => context.go('/onboarding')),
      actions: [
        TextButton(
          onPressed: () => context.go('/login'),
          child: const Text('Sign in'),
        ),
        if (!context.isMobile) ...[
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: () => context.go('/register'),
            child: const Text('Create account'),
          ),
        ],
        SizedBox(width: context.pagePadding - 8),
      ],
    );
  }

  void _clearFilters() => setState(() {
        _what = '';
        _where = '';
        _remoteOnly = false;
        _easyApplyOnly = false;
        _type = null;
      });

  @override
  Widget build(BuildContext context) {
    final firstName =
        ref.watch(authProvider.select((s) => s.user?.firstName)) ?? '';
    final loggedIn = ref.watch(authProvider.select((s) => s.user != null));
    final jobsAsync = ref.watch(jobSearchProvider(_query));
    final applied = appliedJobIds(ref);
    final savedIds = ref.watch(savedJobIdsProvider);
    final desktop = context.isDesktop;

    final searchResult = jobsAsync.value;
    final sort = _sortChoice ??
        (searchResult?.matching == 'ok' ? _Sort.match : _Sort.recent);
    final results = _filter(searchResult?.jobs ?? const [], sort);

    Job? selected;
    if (desktop && results.isNotEmpty) {
      selected = results.firstWhere(
        (j) => j.id == _selectedId,
        orElse: () => results.first,
      );
    }

    final search = JobSearchBar(
      // New key when filters are cleared so the text fields reset too
      key: ValueKey('$_what|$_where'),
      initialWhat: _what,
      initialWhere: _where,
      onSearch: (what, where) => setState(() {
        _what = what;
        _where = where;
      }),
    );

    // Recommendations: logged-in candidate, not while searching
    final showRecommendations = loggedIn && _what.isEmpty && _where.isEmpty;

    final listHeader = <Widget>[
      if (!desktop) ...[search, const SizedBox(height: 20)],
      if (showRecommendations)
        RecommendationsSection(
          onOpen: (job) {
            final inList = results.any((j) => j.id == job.id);
            // Desktop: show it in the side panel if it is in the list
            desktop && inList
                ? setState(() => _selectedId = job.id)
                : JobDetailsPage.open(context, job);
          },
        ),
      Text(
        !loggedIn
            ? 'Browse jobs'
            : firstName.isEmpty
                ? 'Jobs for you'
                : 'Hi $firstName, jobs for you',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 4),
      Text(
        jobsAsync.isLoading && !jobsAsync.hasValue
            ? 'Loading jobs…'
            : '${results.length} ${results.length == 1 ? 'job' : 'jobs'}',
        style: const TextStyle(color: AppColors.muted),
      ),
      if (loggedIn && searchResult != null && searchResult.needsProfile) ...[
        const SizedBox(height: 14),
        _MatchHint(onTap: () => context.go('/candidate/profile')),
      ],
      if (loggedIn && searchResult != null && searchResult.matchingUnavailable)
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text(
            'Match scores are unavailable right now.',
            style: TextStyle(color: AppColors.subtle, fontSize: 12.5),
          ),
        ),
      const SizedBox(height: 14),
      _filters(sort),
      const SizedBox(height: 16),
    ];

    final List<Widget> body;
    if (jobsAsync.hasError && !jobsAsync.hasValue) {
      body = [
        MessageBlock(
          icon: Icons.cloud_off_outlined,
          title: 'Could not load jobs',
          message: apiError(jobsAsync.error!),
          actionLabel: 'Retry',
          onAction: () => ref.invalidate(jobSearchProvider(_query)),
        ),
      ];
    } else if (!jobsAsync.hasValue) {
      body = const [LoadingBlock()];
    } else if (results.isEmpty) {
      body = [
        MessageBlock(
          icon: Icons.search_off,
          title: 'No jobs match your search',
          message: 'Try other keywords or remove some filters.',
          actionLabel: 'Clear filters',
          onAction: _clearFilters,
        ),
      ];
    } else {
      body = [
        for (final job in results)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: JobCard(
              job: job,
              selected: desktop && job.id == selected?.id,
              saved: savedIds.contains(job.id),
              applied: applied.contains(job.id),
              onToggleSave: () => toggleSavedJob(context, ref, job),
              onTap: () => desktop
                  ? setState(() => _selectedId = job.id)
                  : _openOnMobile(job),
            ),
          ),
      ];
    }

    final list = RefreshIndicator(
      onRefresh: () {
        if (loggedIn) {
          ref.invalidate(myApplicationsProvider);
          ref.invalidate(recommendationsProvider);
        }
        return ref.refresh(jobSearchProvider(_query).future);
      },
      child: ListView(
        padding: EdgeInsets.symmetric(
          horizontal: desktop ? 0 : context.pagePadding,
          vertical: 20,
        ),
        children: [...listHeader, ...body],
      ),
    );

    final Widget page = desktop
          ? Column(
              children: [
                Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    color: AppColors.surface,
                    border: Border(
                      bottom: BorderSide(color: AppColors.divider),
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: MaxWidthBox(maxWidth: 900, child: search),
                ),
                Expanded(
                  child: MaxWidthBox(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(width: 440, child: list),
                        const SizedBox(width: 24),
                        Expanded(
                          child: selected == null
                              ? const SizedBox()
                              : Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 20),
                                  child: Card(
                                    clipBehavior: Clip.antiAlias,
                                    child: SingleChildScrollView(
                                      key: ValueKey(selected.id),
                                      padding: const EdgeInsets.all(28),
                                      child: JobDetails(
                                        job: selected,
                                        saved: savedIds.contains(selected.id),
                                        applied: applied.contains(selected.id),
                                        onToggleSave: () => toggleSavedJob(
                                            context, ref, selected!),
                                        onApply: () =>
                                            applyToJob(context, ref, selected!),
                                        onViewApplication: () => context
                                            .go('/candidate/applications'),
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            )
          : MaxWidthBox(
              maxWidth: 720,
              padding: EdgeInsets.zero,
              child: list,
            );

    // Visitors: public header (no account needed to browse jobs)
    if (!loggedIn) {
      return Scaffold(appBar: _publicAppBar(), body: page);
    }

    return AppShell(
      selectedIndex: CandidateTab.findJobs,
      destinations: candidateDestinations,
      onNavigate: onCandidateNavigate,
      body: page,
    );
  }

  Widget _filters(_Sort sort) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _SortChip(
            value: sort,
            onChanged: (s) => setState(() => _sortChoice = s),
          ),
          const SizedBox(width: 8),
          FilterChip(
            avatar: const Icon(Icons.send_rounded, size: 16),
            label: const Text('Easy apply'),
            tooltip: 'Jobs you can apply to inside JobMatch',
            selected: _easyApplyOnly,
            onSelected: (v) => setState(() => _easyApplyOnly = v),
          ),
          const SizedBox(width: 8),
          FilterChip(
            avatar: const Icon(Icons.home_work_outlined, size: 16),
            label: const Text('Remote'),
            selected: _remoteOnly,
            onSelected: (v) => setState(() => _remoteOnly = v),
          ),
          for (final t in _types) ...[
            const SizedBox(width: 8),
            FilterChip(
              label: Text(t),
              selected: _type == t,
              onSelected: (v) => setState(() => _type = v ? t : null),
            ),
          ],
        ],
      ),
    );
  }
}

class _SortChip extends StatelessWidget {
  final _Sort value;
  final ValueChanged<_Sort> onChanged;

  const _SortChip({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_Sort>(
      tooltip: 'Sort jobs',
      onSelected: onChanged,
      itemBuilder: (_) => const [
        PopupMenuItem(value: _Sort.recent, child: Text('Most recent')),
        PopupMenuItem(value: _Sort.match, child: Text('Best match')),
      ],
      child: Chip(
        avatar: const Icon(Icons.sort, size: 16),
        label: Text(
          value == _Sort.match ? 'Sort: Best match' : 'Sort: Most recent',
        ),
      ),
    );
  }
}

/// Shown when the candidate has no skills yet: no match score possible.
class _MatchHint extends StatelessWidget {
  final VoidCallback onTap;
  const _MatchHint({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primarySoft,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const Icon(Icons.auto_awesome, color: AppColors.primary),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'See your AI match for every job',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Add your skills or import your CV in your profile.',
                      style: TextStyle(color: AppColors.muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              TextButton(onPressed: onTap, child: const Text('Complete')),
            ],
          ),
        ),
      ),
    );
  }
}
