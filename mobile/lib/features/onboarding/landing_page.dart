import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../widgets/app_logo.dart';
import '../../widgets/job_search_bar.dart';

/// Public home page (logged-out visitors).
class LandingPage extends StatelessWidget {
  const LandingPage({super.key});

  @override
  Widget build(BuildContext context) {
    final mobile = context.isMobile;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        toolbarHeight: 64,
        titleSpacing: context.pagePadding,
        title: AppLogo(size: 20, onTap: () => context.go('/onboarding')),
        actions: [
          if (!mobile)
            TextButton(
              onPressed: () => context.go('/jobs'),
              style: TextButton.styleFrom(foregroundColor: AppColors.ink),
              child: const Text('Find jobs'),
            ),
          TextButton(
            onPressed: () => context.go('/login'),
            child: const Text('Sign in'),
          ),
          if (!mobile) ...[
            const SizedBox(width: 8),
            const SizedBox(height: 32, child: VerticalDivider()),
            const SizedBox(width: 8),
            TextButton(
              onPressed: () => context.go('/register'),
              style: TextButton.styleFrom(foregroundColor: AppColors.ink),
              child: const Text('Employers / Post a job'),
            ),
          ],
          SizedBox(width: context.pagePadding - 8),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            const _Hero(),
            const _Features(),
            const _EmployerBand(),
            const _Footer(),
          ],
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final mobile = context.isMobile;

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.primarySoft, AppColors.surface],
        ),
      ),
      padding: EdgeInsets.symmetric(vertical: mobile ? 40 : 80),
      child: MaxWidthBox(
        maxWidth: 880,
        child: Column(
          children: [
            Text(
              'Your next job starts here',
              textAlign: TextAlign.center,
              style: mobile
                  ? theme.headlineMedium?.copyWith(fontSize: 28)
                  : theme.headlineLarge?.copyWith(fontSize: 44),
            ),
            const SizedBox(height: 12),
            const Text(
              'Search thousands of opportunities and get matched with the '
              'roles that fit your skills.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 17, color: AppColors.muted, height: 1.5),
            ),
            SizedBox(height: mobile ? 28 : 40),
            // Visitors can search jobs without an account (public /jobs)
            JobSearchBar(
              onSearch: (what, where) => context.go(
                Uri(path: '/jobs', queryParameters: {
                  if (what.isNotEmpty) 'q': what,
                  if (where.isNotEmpty) 'l': where,
                }).toString(),
              ),
            ),
            const SizedBox(height: 20),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 6, right: 4),
                  child: Text(
                    'Popular:',
                    style: TextStyle(
                      color: AppColors.muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                for (final tag in const [
                  'Developer',
                  'Designer',
                  'Data',
                  'Remote',
                  'Internship',
                ])
                  ActionChip(
                    label: Text(tag),
                    onPressed: () => context.go(
                      Uri(path: '/jobs', queryParameters: {'q': tag})
                          .toString(),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Features extends StatelessWidget {
  const _Features();

  @override
  Widget build(BuildContext context) {
    const items = [
      (
        Icons.auto_awesome_outlined,
        'AI job matching',
        'Get a match score for every job based on your skills and experience.',
      ),
      (
        Icons.bolt_outlined,
        'Apply in a few clicks',
        'Create your profile once and apply to jobs quickly.',
      ),
      (
        Icons.groups_2_outlined,
        'Built for recruiters',
        'Post jobs and receive ranked candidates that fit your needs.',
      ),
    ];

    return Padding(
      padding: EdgeInsets.symmetric(vertical: context.isMobile ? 40 : 72),
      child: MaxWidthBox(
        child: Column(
          children: [
            Text(
              'Why JobMatch AI?',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 32),
            LayoutBuilder(
              builder: (context, c) {
                final columns = c.maxWidth >= 900 ? 3 : (c.maxWidth >= 560 ? 2 : 1);
                const gap = 20.0;
                final w = (c.maxWidth - gap * (columns - 1)) / columns;

                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final (icon, title, text) in items)
                      SizedBox(
                        width: w,
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: AppColors.primarySoft,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(icon, color: AppColors.primary),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  title,
                                  style: Theme.of(context).textTheme.titleMedium,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  text,
                                  style: const TextStyle(
                                    color: AppColors.muted,
                                    height: 1.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _EmployerBand extends StatelessWidget {
  const _EmployerBand();

  @override
  Widget build(BuildContext context) {
    final mobile = context.isMobile;

    final text = Column(
      crossAxisAlignment:
          mobile ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        const Text(
          'Hiring? Find the right people faster.',
          style: TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Post a job and get AI-ranked candidates in your dashboard.',
          textAlign: mobile ? TextAlign.center : TextAlign.start,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.8),
            fontSize: 15,
          ),
        ),
      ],
    );

    final button = ElevatedButton(
      onPressed: () => context.go('/register'),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: AppColors.navy,
      ),
      child: const Text('Post a job'),
    );

    return Container(
      width: double.infinity,
      color: AppColors.navy,
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: MaxWidthBox(
        child: mobile
            ? Column(children: [text, const SizedBox(height: 20), button])
            : Row(
                children: [
                  Expanded(child: text),
                  const SizedBox(width: 24),
                  button,
                ],
              ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: MaxWidthBox(
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 12,
          children: [
            const AppLogo(size: 16),
            Text(
              '© ${DateTime.now().year} JobMatch AI. All rights reserved.',
              style: const TextStyle(color: AppColors.subtle, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
