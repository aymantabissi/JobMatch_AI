import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme.dart';
import '../providers/auth_provider.dart';
import '../widgets/app_logo.dart';
import '../features/notifications/notifications_page.dart';
import '../features/onboarding/landing_page.dart';
import '../features/account/account_settings_page.dart';
import '../features/admin/admin_dashboard_page.dart';
import '../features/admin/admin_jobs_page.dart';
import '../features/admin/admin_users_page.dart';
import '../features/auth/forgot_password_page.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/register_screen.dart';
import '../features/auth/two_factor_login_page.dart';
import '../features/auth/verify_email_page.dart';
import '../features/candidate/candidate_home_page.dart';
import '../features/candidate/career_insights_page.dart';
import '../features/candidate/my_applications_page.dart';
import '../features/candidate/profile_page.dart';
import '../features/candidate/saved_jobs_page.dart';
import '../features/recruiter/job_applicants_page.dart';
import '../features/recruiter/post_job_page.dart';
import '../features/recruiter/recruiter_candidates_page.dart';
import '../features/recruiter/recruiter_home_page.dart';
import '../features/recruiter/recruiter_jobs_page.dart';
import '../models/application.dart';

//list de pages can user enter to them without login 
final publicRoutes = [
  '/onboarding',
  '/jobs', // browse jobs without an account
  '/login',
  '/register',
  '/forgot-password',
  '/login/2fa',
];

//donne le page base une role 

String homeForRole(String role) {
  switch (role) {
    case 'recruiter':
      return '/recruiter';

    case 'admin':
      return '/admin';

    default:
      return '/candidate';
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);

  ref.listen(authProvider, (previous, next) {
    refresh.value++;
  });

  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,

    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const Scaffold(
          backgroundColor: AppColors.surface,
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppLogo(size: 28),
                SizedBox(height: 28),
                SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
              ],
            ),
          ),
        ),
      ),

      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const LandingPage(),
      ),

      // Public job search: /jobs?q=flutter&l=casablanca
      GoRoute(
        path: '/jobs',
        builder: (context, state) => CandidateHomePage(
          initialWhat: state.uri.queryParameters['q'] ?? '',
          initialWhere: state.uri.queryParameters['l'] ?? '',
        ),
      ),

      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),

      // Second step of sign-in when 2FA is on (needs the challenge token).
      GoRoute(
        path: '/login/2fa',
        builder: (context, state) => const TwoFactorLoginPage(),
      ),

      // Signed in but the email is not confirmed yet.
      GoRoute(
        path: '/verify-email',
        builder: (context, state) => const VerifyEmailPage(),
      ),

      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),

      GoRoute(
        path: '/candidate',
        builder: (context, state) => const CandidateHomePage(),
        routes: [
          GoRoute(
            path: 'applications',
            builder: (context, state) => const MyApplicationsPage(),
          ),
          GoRoute(
            path: 'profile',
            builder: (context, state) => const ProfilePage(),
          ),
          GoRoute(
            path: 'insights',
            builder: (context, state) => const CareerInsightsPage(),
          ),
          GoRoute(
            path: 'saved',
            builder: (context, state) => const SavedJobsPage(),
          ),
        ],
      ),

      GoRoute(
        path: '/recruiter',
        builder: (context, state) => const RecruiterHomePage(),
        routes: [
          // Jobs tab
          GoRoute(
            path: 'jobs',
            builder: (context, state) => const RecruiterJobsPage(),
            routes: [
              // "new" is declared before ":id" so it is not read as an id.
              // ?from=<id> = duplicate an existing job
              GoRoute(
                path: 'new',
                builder: (context, state) =>
                    PostJobPage(copyFromId: state.uri.queryParameters['from']),
              ),
              GoRoute(
                path: ':id',
                builder: (context, state) =>
                    JobApplicantsPage(jobId: state.pathParameters['id']!),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (context, state) =>
                        PostJobPage(jobId: state.pathParameters['id']),
                  ),
                ],
              ),
            ],
          ),
          // Candidates tab: /recruiter/candidates?status=interview
          GoRoute(
            path: 'candidates',
            builder: (context, state) {
              final status = state.uri.queryParameters['status'];
              return RecruiterCandidatesPage(
                initialStatus: status == null
                    ? null
                    : ApplicationStatus.fromApi(status),
              );
            },
          ),
        ],
      ),

      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordPage(),
      ),

      // Candidates and recruiters (needs to be logged in)
      GoRoute(
        path: '/account',
        builder: (context, state) => const AccountSettingsPage(),
      ),
      GoRoute(
        path: '/notifications',
        builder: (context, state) => const NotificationsPage(),
      ),

      GoRoute(
        path: '/admin',
        builder: (context, state) => const AdminDashboardPage(),
        routes: [
          // /admin/users?q=sara@example.com
          GoRoute(
            path: 'users',
            builder: (context, state) => AdminUsersPage(
              initialQuery: state.uri.queryParameters['q'] ?? '',
            ),
          ),
          GoRoute(
            // /admin/jobs?moderation=pending = review queue
            path: 'jobs',
            builder: (context, state) => AdminJobsPage(
              initialModeration: state.uri.queryParameters['moderation'],
            ),
          ),
        ],
      ),
    ],

    redirect: (context, state) {
      final auth = ref.read(authProvider);
      final loc = state.matchedLocation;

      if (auth.initializing) {
        return loc == '/splash' ? null : '/splash';
      }

      final user = auth.user;

      if (user == null) {
        // Password was right, 2FA code still needed.
        if (auth.pendingTwoFactorToken != null) {
          return loc == '/login/2fa' ? null : '/login/2fa';
        }
        if (loc == '/splash') return '/onboarding';
        if (loc == '/login/2fa') return '/login';
        return publicRoutes.contains(loc) ? null : '/login';
      }

      // Account exists but the email is not confirmed: only this page.
      if (!user.emailVerified) {
        return loc == '/verify-email' ? null : '/verify-email';
      }
      if (loc == '/verify-email') return homeForRole(user.role);

      final home = homeForRole(user.role);

      if (loc == '/splash' || publicRoutes.contains(loc)) {
        return home;
      }

      if (loc.startsWith('/admin') && user.role != 'admin') {
        return home;
      }

      if (loc.startsWith('/recruiter') && user.role != 'recruiter') {
        return home;
      }

      if (loc.startsWith('/candidate') && user.role != 'candidate') {
        return home;
      }

      return null;
    },
  );
   // Kat-nettoyi refresh w router mnin l-provider ytms7.
  ref.onDispose(() {
    refresh.dispose();
    router.dispose();
  });

  return router;
});
