import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mobile/data/admin_repository.dart';
import 'package:mobile/data/application_repository.dart';
import 'package:mobile/data/auth_repository.dart';
import 'package:mobile/data/job_repository.dart';
import 'package:mobile/data/notification_repository.dart';
import 'package:mobile/data/profile_repository.dart';
import 'package:mobile/data/recruiter_repository.dart';
import 'package:mobile/data/saved_job_repository.dart';
import 'package:mobile/models/candidate_profile.dart';
import 'package:mobile/models/career_insights.dart';
import 'package:mobile/data/sample_jobs.dart';
import 'package:mobile/features/recruiter/recruiter_widgets.dart';
import 'package:mobile/main.dart';
import 'package:mobile/models/admin.dart';
import 'package:mobile/models/app_notification.dart';
import 'package:mobile/models/app_user.dart';
import 'package:mobile/models/application.dart';
import 'package:mobile/models/job.dart';
import 'package:mobile/models/recommendation.dart';
import 'package:mobile/models/recruiter_stats.dart';
import 'package:mobile/models/saved_job.dart';
import 'package:mobile/providers/notifications_provider.dart';
import 'package:mobile/router/router.dart';
import 'package:mobile/widgets/job_widgets.dart';

// ---------- Fakes: no network, no secure storage ----------

class _FakeAuthRepository implements AuthRepository {
  final AppUser? user;
  _FakeAuthRepository([this.user]);

  final List<String> calls = [];

  @override
  Future<AppUser?> restoreSession() async => user;

  @override
  Future<AppUser> updateAccount({
    required String fullName,
    String? companyName,
  }) async {
    calls.add('update:$fullName');
    return AppUser(
      id: user!.id,
      fullName: fullName,
      email: user!.email,
      role: user!.role,
      companyName: companyName ?? user!.companyName,
    );
  }

  @override
  Future<AppUser> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    calls.add('password:$currentPassword>$newPassword');
    return user!;
  }

  @override
  Future<void> deleteAccount(String password, {String? code}) async =>
      calls.add(code == null ? 'delete:$password' : 'delete:$password:$code');

  @override
  Future<String> forgotPassword(String email) async {
    calls.add('forgot:$email');
    return 'Code sent';
  }

  @override
  Future<LoginResult> resetPassword({
    required String email,
    required String code,
    required String password,
  }) async {
    calls.add('reset:$email:$code:$password');
    return const LoginResult.loggedIn(_candidate);
  }

  /// Login: "2fa@…" emails need a second step.
  @override
  Future<LoginResult> login(String email, String password) async {
    calls.add('login:$email');
    if (email.startsWith('2fa')) {
      return const LoginResult.needsTwoFactor('challenge-token');
    }
    return const LoginResult.loggedIn(_candidate);
  }

  @override
  Future<AppUser> loginTwoFactor(String twoFactorToken, String code) async {
    calls.add('login2fa:$twoFactorToken:$code');
    if (code != '123456') throw Exception('Invalid code');
    return _candidate.copyWith(twoFactorEnabled: true);
  }

  @override
  Future<AppUser> verifyEmail(String code) async {
    calls.add('verify:$code');
    return user!.copyWith(emailVerified: true);
  }

  @override
  Future<void> resendVerification() async => calls.add('resend');

  @override
  Future<TwoFactorSetup> setupTwoFactor() async {
    calls.add('2fa-setup');
    return const TwoFactorSetup(
      secret: 'JBSWY3DPEHPK3PXP',
      otpauthUrl:
          'otpauth://totp/JobMatch%20AI:a%40b.c?secret=JBSWY3DPEHPK3PXP',
    );
  }

  @override
  Future<(AppUser, List<String>)> enableTwoFactor(String code) async {
    calls.add('2fa-enable:$code');
    return (user!.copyWith(twoFactorEnabled: true), ['AAAA-1111', 'BBBB-2222']);
  }

  @override
  Future<AppUser> disableTwoFactor({
    required String password,
    required String code,
  }) async {
    calls.add('2fa-disable:$password:$code');
    return user!.copyWith(twoFactorEnabled: false);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeJobRepository implements JobRepository {
  /// What the backend says about matching ("ok", "incomplete-profile"…)
  final String? matching;
  _FakeJobRepository([this.matching]);

  @override
  Future<JobSearchResult> search({String what = '', String where = ''}) async =>
      JobSearchResult(sampleJobs.where((j) => j.active).toList(), matching);

  /// AI picks: Machine Learning Engineer + Backend Engineer
  @override
  Future<RecommendationsResult> recommendations({int limit = 10}) async =>
      RecommendationsResult(
        matching == 'ok'
            ? [
                Recommendation(
                  job: sampleJobs.firstWhere((j) => j.id == '5'),
                  reason: 'You have 3 of 4 skills (Python, NLP) · Remote',
                ),
                Recommendation(
                  job: sampleJobs.firstWhere((j) => j.id == '2'),
                  reason: 'You have 2 of 3 skills (Node.js, MongoDB)',
                ),
              ]
            : const [],
        matching,
      );

  @override
  Future<List<Job>> myJobs() async => sampleJobs;

  /// Recruiter edits: (jobId, new title)
  final List<(String, String)> updates = [];

  @override
  Future<Job> update(
    String id, {
    required String title,
    required String location,
    required String description,
    required String type,
    required bool remote,
    String salary = '',
    List<String> requirements = const [],
    List<String> skills = const [],
  }) async {
    updates.add((id, title));
    return sampleJobs.firstWhere((j) => j.id == id);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// In-memory lifecycle: apply / withdraw / list.
class _FakeApplicationRepository implements ApplicationRepository {
  final List<Application> apps = [];

  @override
  Future<Application> apply(String jobId, {String coverLetter = ''}) async {
    final job = sampleJobs.firstWhere((j) => j.id == jobId);
    final app = Application(
      id: 'a${apps.length + 1}',
      status: ApplicationStatus.submitted,
      jobId: jobId,
      job: job,
      coverLetter: coverLetter,
      createdAt: DateTime(2026, 11, 18),
      history: [
        ApplicationEvent(
          status: ApplicationStatus.submitted,
          at: DateTime(2026, 11, 18),
        ),
      ],
    );
    apps.add(app);
    return app;
  }

  @override
  Future<List<Application>> mine() async => List.of(apps);

  @override
  Future<ApplicationDetail> getById(String applicationId) async =>
      ApplicationDetail(apps.firstWhere((a) => a.id == applicationId), []);

  @override
  Future<List<Application>> forJob(String jobId) async =>
      apps.where((a) => a.jobId == jobId).toList();

  /// Recruiter status changes: (applicationId, status)
  final List<(String, ApplicationStatus)> moves = [];

  @override
  Future<ApplicationDetail> updateStatus(
    String applicationId,
    ApplicationStatus status, {
    String note = '',
  }) async {
    moves.add((applicationId, status));
    return ApplicationDetail(
      Application(id: applicationId, status: status, jobId: '1'),
      status.nextSteps,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// In-memory bookmarks.
/// Recruiter dashboard data: Sara (new, 90%) and Omar (interview, 70%).
class _FakeRecruiterRepository implements RecruiterRepository {
  static final _sara = Application(
    id: 'r1',
    status: ApplicationStatus.submitted,
    jobId: '1',
    job: sampleJobs.firstWhere((j) => j.id == '1'),
    candidateName: 'Sara El Amrani',
    candidateEmail: 'sara@example.com',
    candidateHeadline: 'Flutter Developer',
    matchScore: 90,
    createdAt: DateTime.now(),
  );
  static final _omar = Application(
    id: 'r2',
    status: ApplicationStatus.interview,
    jobId: '2',
    job: sampleJobs.firstWhere((j) => j.id == '2'),
    candidateName: 'Omar Idrissi',
    candidateEmail: 'omar@example.com',
    matchScore: 70,
    createdAt: DateTime.now(),
  );

  @override
  Future<RecruiterStats> stats() async => RecruiterStats(
    openJobs: 6,
    closedJobs: 1,
    totalJobs: 7,
    activeApplicants: 2,
    newThisWeek: 2,
    pipeline: const {
      ApplicationStatus.submitted: 1,
      ApplicationStatus.interview: 1,
    },
    recent: [_sara, _omar],
  );

  @override
  Future<List<Application>> applications({
    ApplicationStatus? status,
    String? jobId,
  }) async => [_sara, _omar]
      .where((a) => status == null || a.status == status)
      .where((a) => jobId == null || a.jobId == jobId)
      .toList();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// In-memory notifications: 2 unread status updates.
class _FakeNotificationRepository implements NotificationRepository {
  final List<AppNotification> items = [
    AppNotification(
      id: 'n1',
      type: 'application_status',
      title: 'Interview invitation',
      message: 'Atlas Digital wants to interview you for Flutter Developer.',
      link: '/candidate/applications',
      status: ApplicationStatus.interview,
      createdAt: DateTime.now().subtract(const Duration(hours: 2)),
    ),
    AppNotification(
      id: 'n2',
      type: 'application_status',
      title: "You're shortlisted!",
      message: 'Souk Tech shortlisted you for Backend Engineer.',
      link: '/candidate/applications',
      status: ApplicationStatus.shortlisted,
      createdAt: DateTime.now().subtract(const Duration(days: 1)),
    ),
  ];

  int get unread => items.where((n) => !n.read).length;

  @override
  Future<NotificationsState> list({int limit = 50}) async =>
      NotificationsState(items: List.of(items), unreadCount: unread);

  @override
  Future<void> markAsRead(String id) async {
    final i = items.indexWhere((n) => n.id == id);
    if (i >= 0) items[i] = items[i].markedRead();
  }

  @override
  Future<void> markAllAsRead() async {
    for (var i = 0; i < items.length; i++) {
      items[i] = items[i].markedRead();
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSavedJobRepository implements SavedJobRepository {
  final List<SavedJob> saved = [];

  @override
  Future<List<SavedJob>> list() async => List.of(saved);

  @override
  Future<void> save(String jobId) async {
    if (saved.any((s) => s.job.id == jobId)) return;
    final job = sampleJobs.firstWhere((j) => j.id == jobId);
    saved.insert(0, SavedJob(job: job, savedAt: DateTime.now()));
  }

  @override
  Future<void> unsave(String jobId) async =>
      saved.removeWhere((s) => s.job.id == jobId);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeProfileRepository implements ProfileRepository {
  CandidateProfile profile = const CandidateProfile(
    headline: 'Flutter Developer',
    cv: CvInfo(originalName: 'Sara CV.pdf', size: 240000),
  );
  int saves = 0;

  @override
  Future<CandidateProfile> getMine() async => profile;

  /// What the ai-service "found" in the CV
  @override
  Future<CandidateProfile> parseCv() async => const CandidateProfile(
    headline: 'Full-Stack Developer',
    location: 'Oujda, Maroc',
    skills: ['React', 'Node.js', 'Dart'],
    experience: [
      Experience(title: 'Internship', company: 'Atlas', period: '2025'),
    ],
    education: [
      Education(school: 'UPM', degree: 'Master', period: '2025 – 2027'),
    ],
  );

  @override
  Future<CandidateProfile> save(CandidateProfile p) async {
    saves++;
    profile = p.copyWith(cv: profile.cv);
    return profile;
  }

  @override
  Future<CandidateProfile> saveSkills(List<String> skills) async {
    profile = CandidateProfile(
      headline: profile.headline,
      skills: skills,
      cv: profile.cv,
    );
    return profile;
  }

  /// What the ai-service "computed" from the open jobs
  @override
  Future<CareerInsights> insights() async => CareerInsights(
    enoughProfile: true,
    profileScore: 55,
    checklist: const [
      ProfileTip(
        key: 'headline',
        label: 'Headline',
        done: true,
        points: 15,
        tip: '',
      ),
      ProfileTip(
        key: 'about',
        label: 'About you',
        done: false,
        points: 10,
        tip: 'Write 2-3 sentences about what you do best.',
      ),
    ],
    jobsAnalysed: 40,
    relevantJobs: 8,
    averageScore: 52,
    strongMatches: 1,
    skillGaps: [
      if (!profile.skills.contains('Docker'))
        const SkillGap(
          skill: 'Docker',
          jobs: 5,
          share: 63,
          averageGain: 12,
          newStrongMatches: 2,
          exampleJobs: ['DevOps Engineer · Atlas'],
        ),
    ],
    strengths: const [(skill: 'Flutter', jobs: 6)],
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAdminRepository implements AdminRepository {
  final List<String> calls = [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  List<AdminUser> userList = [
    const AdminUser(
      id: 'u1',
      fullName: 'Sara El Amrani',
      email: 'sara@example.com',
      role: 'candidate',
      applicationsCount: 3,
    ),
    const AdminUser(
      id: 'u2',
      fullName: 'Youssef Benali',
      email: 'youssef@example.com',
      role: 'recruiter',
      companyName: 'Atlas Digital',
      jobsCount: 2,
    ),
    const AdminUser(
      id: 'u3',
      fullName: 'Boss Admin',
      email: 'boss@example.com',
      role: 'admin',
    ),
  ];

  List<AdminJob> jobList = [
    const AdminJob(
      id: 'j1',
      title: 'Flutter Developer',
      company: 'Atlas Digital',
      location: 'Rabat',
      applicants: 4,
      recruiterName: 'Youssef Benali',
      recruiterEmail: 'youssef@example.com',
    ),
    const AdminJob(
      id: 'j2',
      title: 'Remote Backend Engineer',
      company: 'Remote Co',
      location: 'Remote',
      source: 'remotive',
      externalUrl: 'https://remotive.com/x',
    ),
    // Review queue (anti-spam)
    const AdminJob(
      id: 'j3',
      title: 'DevOps Engineer',
      company: 'Souk Tech',
      location: 'Tanger',
      moderation: 'pending',
      description: 'Run our Kubernetes clusters.',
      recruiterName: 'Nadia Chraibi',
      recruiterEmail: 'nadia@example.com',
    ),
    const AdminJob(
      id: 'j4',
      title: 'Earn 5000 MAD a day from home',
      company: 'Easy Money',
      location: 'Remote',
      moderation: 'pending',
      description: 'Send us 200 MAD to start.',
    ),
  ];

  AdminJob _withModeration(AdminJob j, String moderation) => AdminJob(
    id: j.id,
    title: j.title,
    company: j.company,
    location: j.location,
    source: j.source,
    moderation: moderation,
    description: j.description,
  );

  @override
  Future<AdminJob> approveJob(String id) async {
    calls.add('approve:$id');
    jobList = [
      for (final j in jobList) j.id == id ? _withModeration(j, 'approved') : j,
    ];
    return jobList.firstWhere((j) => j.id == id);
  }

  @override
  Future<AdminJob> rejectJob(String id, String reason) async {
    calls.add('reject:$id:$reason');
    jobList = [
      for (final j in jobList) j.id == id ? _withModeration(j, 'rejected') : j,
    ];
    return jobList.firstWhere((j) => j.id == id);
  }

  @override
  Future<AdminStats> stats() async => AdminStats(
    users: 128,
    candidates: 100,
    recruiters: 27,
    admins: 1,
    suspended: 2,
    openJobs: 42,
    applications: 310,
    averageMatchScore: 67,
    pendingJobs: jobList.where((j) => j.pendingReview).length,
    signups: [
      for (var i = 13; i >= 0; i--)
        (
          day: DateTime(2026, 12, 9).subtract(Duration(days: i)),
          count: i == 0 ? 9 : i % 3,
        ),
    ],
    recentUsers: userList,
  );

  @override
  Future<AdminPage<AdminUser>> users(AdminUserQuery query) async {
    calls.add('users:${query.q}:${query.role}:${query.status}');
    final list = userList
        .where((u) => query.role == null || u.role == query.role)
        .where((u) => query.q.isEmpty || u.email.contains(query.q))
        .toList();
    return AdminPage(items: list, total: list.length);
  }

  @override
  Future<(AdminUser, int)> setSuspended(String id, bool suspended) async {
    calls.add('suspend:$id:$suspended');
    userList = [
      for (final u in userList)
        u.id == id
            ? AdminUser(
                id: u.id,
                fullName: u.fullName,
                email: u.email,
                role: u.role,
                suspended: suspended,
              )
            : u,
    ];
    return (userList.firstWhere((u) => u.id == id), 0);
  }

  @override
  Future<void> deleteUser(String id) async {
    calls.add('delete-user:$id');
    userList = userList.where((u) => u.id != id).toList();
  }

  @override
  Future<AdminPage<AdminJob>> jobs(AdminJobQuery query) async {
    calls.add('jobs:${query.source}:${query.moderation}');
    final list = jobList
        .where(
          (j) =>
              query.source == null ||
              (query.source == 'internal') == j.internal,
        )
        .where(
          (j) => query.moderation == null || j.moderation == query.moderation,
        )
        .toList();
    return AdminPage(items: list, total: list.length);
  }

  @override
  Future<AdminJob> setJobStatus(String id, String status) async {
    calls.add('job-status:$id:$status');
    jobList = [
      for (final j in jobList)
        j.id == id
            ? AdminJob(
                id: j.id,
                title: j.title,
                company: j.company,
                location: j.location,
                source: j.source,
                status: status,
                blockedByAdmin: status == 'closed',
                applicants: j.applicants,
              )
            : j,
    ];
    return jobList.firstWhere((j) => j.id == id);
  }

  @override
  Future<void> deleteJob(String id) async {
    calls.add('delete-job:$id');
    jobList = jobList.where((j) => j.id != id).toList();
  }
}

// ---------- Helpers ----------

const _candidate = AppUser(
  id: '1',
  fullName: 'Sara El Amrani',
  email: 'sara@example.com',
  role: 'candidate',
);

const _recruiter = AppUser(
  id: '2',
  fullName: 'Youssef Benali',
  email: 'youssef@example.com',
  role: 'recruiter',
  companyName: 'Atlas Digital',
);

const _admin = AppUser(
  id: '3',
  fullName: 'Boss Admin',
  email: 'boss@example.com',
  role: 'admin',
);

const _sizes = {
  'mobile': Size(375, 812),
  'tablet': Size(800, 1100),
  'desktop': Size(1440, 900),
};

typedef _Fakes = ({
  _FakeApplicationRepository applications,
  _FakeProfileRepository profile,
  _FakeSavedJobRepository saved,
  _FakeNotificationRepository notifications,
  _FakeJobRepository jobs,
  _FakeAuthRepository auth,
  _FakeAdminRepository admin,
});

Future<_Fakes> _pumpApp(
  WidgetTester tester,
  Size size, [
  AppUser? user,
  // Candidate: scores are available unless a test says otherwise
  String? matching = 'ok',
]) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final applications = _FakeApplicationRepository();
  final profile = _FakeProfileRepository();
  final saved = _FakeSavedJobRepository();
  final notifications = _FakeNotificationRepository();
  final auth = _FakeAuthRepository(user);
  final admin = _FakeAdminRepository();
  final jobs = _FakeJobRepository(user?.role == 'candidate' ? matching : null);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        adminRepositoryProvider.overrideWithValue(admin),
        jobRepositoryProvider.overrideWithValue(jobs),
        recruiterRepositoryProvider.overrideWithValue(
          _FakeRecruiterRepository(),
        ),
        applicationRepositoryProvider.overrideWithValue(applications),
        profileRepositoryProvider.overrideWithValue(profile),
        savedJobRepositoryProvider.overrideWithValue(saved),
        notificationRepositoryProvider.overrideWithValue(notifications),
        // No 30 s polling timer in tests
        notificationPollIntervalProvider.overrideWithValue(null),
      ],
      child: const MyApp(),
    ),
  );
  await tester.pumpAndSettle();
  return (
    applications: applications,
    profile: profile,
    saved: saved,
    notifications: notifications,
    jobs: jobs,
    auth: auth,
    admin: admin,
  );
}

/// The job list is lazy (only visible cards are built): scroll it until
/// [finder] exists, then make it visible.
Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  final list = find
      .descendant(of: find.byType(ListView), matching: find.byType(Scrollable))
      .first;
  // Back to the top first, then scroll down step by step
  await tester.drag(list, const Offset(0, 5000));
  await tester.pumpAndSettle();
  // Only look inside the list (on desktop the details panel repeats texts)
  final inList = find.descendant(of: find.byType(ListView), matching: finder);
  await tester.scrollUntilVisible(inList, 200, scrollable: list);
  await tester.ensureVisible(inList.first);
  await tester.pumpAndSettle();
}

void main() {
  for (final entry in _sizes.entries) {
    final name = entry.key;
    final size = entry.value;

    testWidgets('[$name] landing -> login -> register', (tester) async {
      await _pumpApp(tester, size);

      expect(find.text('Your next job starts here'), findsOneWidget);

      await tester.tap(find.widgetWithText(TextButton, 'Sign in').first);
      await tester.pumpAndSettle();
      expect(find.text('Welcome back'), findsOneWidget);

      await tester.tap(find.text('Create an account'));
      await tester.pumpAndSettle();
      expect(find.text('Create your account'), findsOneWidget);

      await tester.tap(find.text('Recruiter'));
      await tester.pumpAndSettle();
      expect(find.text('Company name'), findsOneWidget);
    });

    testWidgets('[$name] visitor browses public jobs (internal + Remotive)', (
      tester,
    ) async {
      await _pumpApp(tester, size); // not logged in

      await tester.tap(find.widgetWithText(ElevatedButton, 'Find jobs'));
      await tester.pumpAndSettle();
      expect(find.text('Browse jobs'), findsOneWidget);

      // Imported job: "via Remotive" + apply on the original site
      final external = find.text('Senior React Engineer');
      await _scrollTo(tester, external);
      expect(find.text('via Remotive'), findsOneWidget);
      await tester.tap(external.first);
      await tester.pumpAndSettle();
      expect(find.text('Apply on Remotive'), findsOneWidget);
      expect(find.textContaining('Source: Remotive'), findsOneWidget);
      if (size.width < 1024) {
        await tester.pageBack();
        await tester.pumpAndSettle();
      }

      // Internal job: applying asks the visitor to sign in
      final internal = find.text('Flutter Developer');
      await _scrollTo(tester, internal);
      await tester.tap(internal.first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply now'));
      await tester.pumpAndSettle();
      expect(find.text('Welcome back'), findsOneWidget);
    });

    testWidgets('[$name] candidate: best match first + match explanation', (
      tester,
    ) async {
      await _pumpApp(tester, size, _candidate);

      // Scores available -> sorted by "Best match" automatically
      expect(find.text('Sort: Best match'), findsOneWidget);
      expect(find.text('94% match'), findsWidgets);

      // Desktop: the best match is already open in the side panel
      if (size.width < 1024) {
        final card = find.text('Flutter Developer');
        await _scrollTo(tester, card);
        await tester.tap(card.first);
        await tester.pumpAndSettle();
      }

      expect(find.text('Your AI match'), findsOneWidget);
      expect(find.text('Skills you have (4)'), findsOneWidget);
      expect(find.text('Skills to learn (1)'), findsOneWidget);
    });

    testWidgets('[$name] candidate without skills sees the profile hint', (
      tester,
    ) async {
      await _pumpApp(tester, size, _candidate, 'incomplete-profile');

      expect(find.text('See your AI match for every job'), findsOneWidget);
      expect(find.text('Sort: Most recent'), findsOneWidget);

      await tester.tap(find.text('Complete'));
      await tester.pumpAndSettle();
      expect(find.text('My profile'), findsOneWidget);
    });

    testWidgets('[$name] candidate: save a job, see it in Saved jobs, unsave', (
      tester,
    ) async {
      final fakes = await _pumpApp(tester, size, _candidate);

      // Bookmark "Flutter Developer" from the job list
      final card = find.ancestor(
        of: find.text('Flutter Developer').first,
        matching: find.byType(JobCard),
      );
      await _scrollTo(tester, find.text('Flutter Developer'));
      await tester.tap(
        find.descendant(of: card, matching: find.byTooltip('Save job')),
      );
      await tester.pumpAndSettle();
      expect(fakes.saved.saved.single.job.id, '1');

      await tester.pump(const Duration(seconds: 4)); // toast
      await tester.pumpAndSettle();

      // Saved jobs tab
      await tester.tap(find.text('Saved jobs').last);
      await tester.pumpAndSettle();
      expect(find.text('All (1)'), findsOneWidget);
      expect(find.text('Flutter Developer'), findsOneWidget);
      expect(find.textContaining('Saved today'), findsOneWidget);

      // Unsave from the saved page
      await tester.tap(find.byTooltip('Remove from saved'));
      await tester.pumpAndSettle();
      expect(fakes.saved.saved, isEmpty);
      expect(find.text('No saved jobs yet'), findsOneWidget);
    });

    testWidgets('[$name] visitor: saving a job asks to sign in', (
      tester,
    ) async {
      await _pumpApp(tester, size);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Find jobs'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Save job').first);
      await tester.pumpAndSettle();
      expect(find.text('Welcome back'), findsOneWidget);
    });

    testWidgets('[$name] notifications: badge, open one, mark all read', (
      tester,
    ) async {
      final fakes = await _pumpApp(tester, size, _candidate);

      // Bell shows 2 unread
      expect(find.byTooltip('Notifications (2 unread)'), findsOneWidget);
      await tester.tap(find.byTooltip('Notifications (2 unread)'));
      await tester.pumpAndSettle();

      expect(find.text('Notifications'), findsWidgets);
      expect(find.text('Interview invitation'), findsOneWidget);
      expect(find.text('Unread (2)'), findsOneWidget);

      // Open one: marked read + goes to the applications page
      await tester.tap(find.text('Interview invitation'));
      await tester.pumpAndSettle();
      expect(fakes.notifications.items.first.read, isTrue);
      expect(find.text('My applications'), findsOneWidget);
      expect(find.byTooltip('Notifications (1 unread)'), findsOneWidget);

      // Mark all as read
      await tester.tap(find.byTooltip('Notifications (1 unread)'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.done_all));
      await tester.pumpAndSettle();
      expect(fakes.notifications.unread, 0);
      expect(find.text('Unread (0)'), findsOneWidget);
      expect(find.byIcon(Icons.done_all), findsNothing);
    });

    testWidgets('[$name] recruiter also has the notification bell', (
      tester,
    ) async {
      await _pumpApp(tester, size, _recruiter);
      expect(find.byTooltip('Notifications (2 unread)'), findsOneWidget);
    });

    testWidgets('[$name] candidate: "Recommended for you" section', (
      tester,
    ) async {
      await _pumpApp(tester, size, _candidate);

      expect(find.text('Recommended for you'), findsOneWidget);
      expect(
        find.text('You have 3 of 4 skills (Python, NLP) · Remote'),
        findsOneWidget,
      );

      await tester.tap(
        find.text('You have 3 of 4 skills (Python, NLP) · Remote'),
      );
      await tester.pumpAndSettle();

      if (size.width < 1024) {
        // Mobile / tablet: details page
        expect(find.widgetWithText(AppBar, 'Job details'), findsOneWidget);
      }
      expect(find.text('Machine Learning Engineer'), findsWidgets);
      expect(find.text('Your AI match'), findsOneWidget);
    });

    testWidgets('[$name] no recommendations while searching or for visitors', (
      tester,
    ) async {
      await _pumpApp(tester, size);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Find jobs'));
      await tester.pumpAndSettle();
      expect(find.text('Recommended for you'), findsNothing);
    });

    testWidgets('[$name] candidate: "Easy apply" filter hides imported jobs', (
      tester,
    ) async {
      await _pumpApp(tester, size, _candidate);

      // 5 open internal jobs + 1 imported (Remotive)
      expect(find.text('6 jobs'), findsOneWidget);

      // On small screens the chip is off-screen in the horizontal filter row
      final chip = find.widgetWithText(FilterChip, 'Easy apply');
      await tester.ensureVisible(chip);
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(tester.widget<FilterChip>(chip).selected, isTrue);

      // Back to the top of the list to read the job count
      final list = find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.drag(list, const Offset(0, 5000));
      await tester.pumpAndSettle();
      expect(find.text('5 jobs'), findsOneWidget);
      expect(find.text('via Remotive'), findsNothing);
    });

    testWidgets('[$name] candidate: apply then see it in Applications', (
      tester,
    ) async {
      final apps = (await _pumpApp(tester, size, _candidate)).applications;

      expect(find.text('Hi Sara, jobs for you'), findsOneWidget);
      expect(find.text('Flutter Developer'), findsWidgets);

      // Mobile/tablet: opens the details page. Desktop: selects the job.
      final card = find.text('Flutter Developer').first;
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      await tester.tap(card);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Apply now'));
      await tester.pumpAndSettle();
      expect(find.text('Apply to Atlas Digital'), findsOneWidget);
      // Resume from the profile is shown in the apply form
      expect(find.text('Sara CV.pdf'), findsOneWidget);

      await tester.enterText(find.byType(TextField).last, 'Hello!');
      await tester.tap(find.text('Submit application'));
      await tester.pumpAndSettle();

      expect(apps.apps, hasLength(1));
      expect(apps.apps.single.coverLetter, 'Hello!');
      expect(find.text('Applied · View status'), findsOneWidget);

      await tester.tap(find.text('Applied · View status'));
      await tester.pumpAndSettle();

      expect(find.text('My applications'), findsOneWidget);
      expect(find.text('Active (1)'), findsOneWidget);
    });

    testWidgets('[$name] candidate: edit profile and save', (tester) async {
      final fakes = await _pumpApp(tester, size, _candidate);

      await tester.tap(find.text('Profile').last);
      await tester.pumpAndSettle();

      expect(find.text('My profile'), findsOneWidget);
      expect(find.text('Sara CV.pdf'), findsOneWidget);
      expect(find.text('Profile strength'), findsOneWidget);

      final skillField = find.widgetWithText(
        TextField,
        'Add a skill (e.g. Flutter) and press Enter',
      );
      await tester.ensureVisible(skillField);
      await tester.enterText(skillField, 'Dart');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(InputChip, 'Dart'), findsOneWidget);

      final save = find.text('Save profile');
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();

      expect(fakes.profile.saves, 1);
      expect(fakes.profile.profile.skills, ['Dart']);
      expect(fakes.profile.profile.headline, 'Flutter Developer');
    });

    testWidgets('[$name] candidate: AI advice, add a missing skill', (
      tester,
    ) async {
      final fakes = await _pumpApp(tester, size, _candidate);

      await tester.tap(find.text('Profile').last);
      await tester.pumpAndSettle();

      final open = find.text('See what to improve with AI');
      await tester.ensureVisible(open);
      await tester.pumpAndSettle();
      await tester.tap(open);
      await tester.pumpAndSettle();

      expect(find.text('Improve my profile'), findsOneWidget);
      expect(find.text('Docker'), findsOneWidget);
      expect(find.text('+12 pts'), findsOneWidget);
      expect(
        find.text('Asked by 5 of the 8 jobs that fit you'),
        findsOneWidget,
      );
      expect(find.text('About you'), findsOneWidget);

      final add = find.text('I know Docker — add it to my profile');
      await tester.ensureVisible(add);
      await tester.pumpAndSettle();
      await tester.tap(add);
      await tester.pumpAndSettle();

      expect(fakes.profile.profile.skills, ['Docker']);
      // Insights reloaded: Docker is no longer a gap
      expect(find.text('Docker'), findsNothing);
    });

    testWidgets('[$name] candidate: fill profile from CV', (tester) async {
      final fakes = await _pumpApp(tester, size, _candidate);

      await tester.tap(find.text('Profile').last);
      await tester.pumpAndSettle();

      final fill = find.text('Fill profile from CV');
      await tester.ensureVisible(fill);
      await tester.pumpAndSettle();
      await tester.tap(fill);
      await tester.pumpAndSettle();

      expect(find.text('Found in your CV'), findsOneWidget);
      // Headline already filled -> not pre-selected (no overwrite);
      // location + 3 skills + 1 experience + 1 education are pre-selected.
      expect(find.text('Import 6 items'), findsOneWidget);
      expect(find.text('Replaces: Flutter Developer'), findsOneWidget);

      await tester.tap(find.text('Import 6 items'));
      await tester.pumpAndSettle();

      expect(find.text('Found in your CV'), findsNothing);
      expect(find.widgetWithText(InputChip, 'React'), findsOneWidget);
      expect(find.text('Internship'), findsOneWidget);

      // Wait for the "items added" toast to disappear (it covers the button)
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();

      final save = find.text('Save profile');
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();

      final saved = fakes.profile.profile;
      expect(saved.headline, 'Flutter Developer'); // kept
      expect(saved.location, 'Oujda, Maroc');
      expect(saved.skills, ['React', 'Node.js', 'Dart']);
      expect(saved.experience.single.company, 'Atlas');
      expect(saved.education.single.school, 'UPM');
    });

    testWidgets('[$name] register refuses a weak password', (tester) async {
      await _pumpApp(tester, size);
      await tester.tap(find.widgetWithText(TextButton, 'Sign in').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create an account'));
      await tester.pumpAndSettle();

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Sara');
      await tester.enterText(fields.at(1), 'sara@example.com');
      await tester.enterText(fields.at(2), 'abc123'); // too short
      final submit = find.widgetWithText(ElevatedButton, 'Create account');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text('Minimum 8 caractères'), findsOneWidget);

      await tester.enterText(fields.at(2), 'abcdefgh'); // no digit
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text('Au moins un chiffre'), findsOneWidget);
    });

    testWidgets('[$name] forgot password: code + new password -> logged in', (
      tester,
    ) async {
      final fakes = await _pumpApp(tester, size);
      await tester.tap(find.widgetWithText(TextButton, 'Sign in').first);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Forgot password?'));
      await tester.pumpAndSettle();
      expect(find.text('Forgot your password?'), findsOneWidget);

      await tester.enterText(
        find.byType(TextFormField).first,
        'sara@example.com',
      );
      await tester.tap(find.text('Send code'));
      await tester.pumpAndSettle();
      expect(find.text('Check your email'), findsOneWidget);

      await tester.pump(const Duration(seconds: 4)); // toast
      await tester.pumpAndSettle();

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), '123456');
      await tester.enterText(fields.at(1), 'NewPassw0rd');
      final reset = find.text('Reset password');
      await tester.ensureVisible(reset);
      await tester.tap(reset);
      await tester.pumpAndSettle();

      expect(fakes.auth.calls, [
        'forgot:sara@example.com',
        'reset:sara@example.com:123456:NewPassw0rd',
      ]);
      // Logged in -> candidate home
      expect(find.text('Hi Sara, jobs for you'), findsOneWidget);
    });

    testWidgets('[$name] 2FA login: password, then authenticator code', (
      tester,
    ) async {
      final fakes = await _pumpApp(tester, size);
      await tester.tap(find.widgetWithText(TextButton, 'Sign in').first);
      await tester.pumpAndSettle();

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), '2fa@example.com');
      await tester.enterText(fields.at(1), 'Passw0rd1');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Sign in'));
      await tester.pumpAndSettle();

      // Not logged in yet: the code page is shown
      expect(find.text('Authentication code'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).first, '123456');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Verify'));
      await tester.pumpAndSettle();

      expect(fakes.auth.calls, [
        'login:2fa@example.com',
        'login2fa:challenge-token:123456',
      ]);
      expect(find.text('Hi Sara, jobs for you'), findsOneWidget);
    });

    testWidgets('[$name] unverified email -> code page -> home', (
      tester,
    ) async {
      final fakes = await _pumpApp(
        tester,
        size,
        _candidate.copyWith(emailVerified: false),
      );

      // Every page redirects to the verification page
      expect(find.text('Verification code'), findsOneWidget);
      expect(find.text('Hi Sara, jobs for you'), findsNothing);

      await tester.enterText(find.byType(TextFormField).first, '654321');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Verify'));
      await tester.pumpAndSettle();

      expect(fakes.auth.calls.last, 'verify:654321');
      expect(find.text('Hi Sara, jobs for you'), findsOneWidget);
    });

    testWidgets('[$name] account settings: turn on 2FA with a QR code', (
      tester,
    ) async {
      final fakes = await _pumpApp(tester, size, _candidate);
      await tester.tap(find.byTooltip('Account menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Account settings'));
      await tester.pumpAndSettle();

      final turnOn = find.text('Turn on 2FA');
      await tester.ensureVisible(turnOn);
      await tester.tap(turnOn);
      await tester.pumpAndSettle();

      // QR code + secret + code field
      expect(find.text('JBSWY3DPEHPK3PXP'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('2fa-code')), '123456');
      await tester.tap(find.text('Turn on'));
      await tester.pumpAndSettle();
      expect(fakes.auth.calls.last, '2fa-enable:123456');

      // Recovery codes shown once
      expect(find.text('AAAA-1111'), findsOneWidget);
      await tester.tap(find.text('I saved them'));
      await tester.pumpAndSettle();
      expect(find.text('Turn off'), findsOneWidget);

      // Deleting the account now also asks for a code
      await tester.pump(const Duration(seconds: 4)); // toast
      await tester.pumpAndSettle();
      final delete = find.text('Delete my account');
      await tester.ensureVisible(delete);
      await tester.tap(delete);
      await tester.pumpAndSettle();
      final dialogFields = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      expect(dialogFields, findsNWidgets(2));
      await tester.enterText(dialogFields.at(0), 'Passw0rd1');
      await tester.enterText(dialogFields.at(1), 'AAAA-1111');
      await tester.tap(find.text('Delete forever'));
      await tester.pumpAndSettle();
      expect(fakes.auth.calls.last, 'delete:Passw0rd1:AAAA-1111');
    });

    testWidgets('[$name] account settings: name, password, delete', (
      tester,
    ) async {
      final fakes = await _pumpApp(tester, size, _candidate);

      // Open from the account menu
      await tester.tap(find.byTooltip('Account menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Account settings'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Account settings'), findsOneWidget);

      // Name
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Sara Amrani');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Save'));
      await tester.pumpAndSettle();
      expect(fakes.auth.calls.last, 'update:Sara Amrani');

      // Password: confirmation must match
      await tester.enterText(fields.at(1), 'OldPassw0rd');
      await tester.enterText(fields.at(2), 'NewPassw0rd');
      await tester.enterText(fields.at(3), 'Different1');
      final change = find.widgetWithText(ElevatedButton, 'Change password');
      await tester.ensureVisible(change);
      await tester.tap(change);
      await tester.pumpAndSettle();
      expect(
        find.text('Les mots de passe ne correspondent pas'),
        findsOneWidget,
      );

      await tester.enterText(fields.at(3), 'NewPassw0rd');
      await tester.tap(change);
      await tester.pumpAndSettle();
      expect(fakes.auth.calls.last, 'password:OldPassw0rd>NewPassw0rd');

      // Delete account -> back to the landing page
      await tester.pump(const Duration(seconds: 4)); // toast
      await tester.pumpAndSettle();
      final delete = find.text('Delete my account');
      await tester.ensureVisible(delete);
      await tester.tap(delete);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'NewPassw0rd',
      );
      await tester.tap(find.text('Delete forever'));
      await tester.pumpAndSettle();
      expect(fakes.auth.calls.last, 'delete:NewPassw0rd');
      expect(find.text('Your next job starts here'), findsOneWidget);
    });

    testWidgets('[$name] recruiter dashboard', (tester) async {
      await _pumpApp(tester, size, _recruiter);

      expect(find.text('Welcome, Youssef'), findsOneWidget);
      expect(find.text('Active applicants'), findsOneWidget);
      expect(find.text('Hiring pipeline'), findsOneWidget);
      expect(find.text('Interview: 1'), findsOneWidget);
      expect(find.text('Latest applicants'), findsOneWidget);
      expect(find.text('Sara El Amrani'), findsOneWidget);

      // Job of a latest job opens its applicants page
      final job = find.text('Your latest jobs');
      await tester.ensureVisible(job);
      await tester.pumpAndSettle();
      expect(job, findsOneWidget);
    });

    testWidgets('[$name] recruiter Jobs tab: filter + applicants page', (
      tester,
    ) async {
      await _pumpApp(tester, size, _recruiter);

      await tester.tap(find.text('Jobs').last);
      await tester.pumpAndSettle();
      expect(find.text('Job posts'), findsOneWidget);
      expect(find.text('6 open · 1 closed'), findsOneWidget);

      await tester.tap(find.text('Closed (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Data Analyst Intern'), findsOneWidget);
      expect(find.text('Flutter Developer'), findsNothing);

      await tester.tap(find.text('Data Analyst Intern'));
      await tester.pumpAndSettle();
      expect(find.text('No applicants yet'), findsOneWidget);
      expect(find.text('Reopen job'), findsOneWidget);
    });

    testWidgets('[$name] recruiter edits a job from the jobs menu', (
      tester,
    ) async {
      final fakes = await _pumpApp(tester, size, _recruiter);

      await tester.tap(find.text('Jobs').last);
      await tester.pumpAndSettle();
      // "⋮" menu of the "Flutter Developer" row
      final row = find
          .ancestor(
            of: find.text('Flutter Developer'),
            matching: find.byType(InkWell),
          )
          .first;
      final menu = find.descendant(
        of: row,
        matching: find.byTooltip('Job actions'),
      );
      await tester.ensureVisible(menu);
      await tester.pumpAndSettle();
      await tester.tap(menu);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit').last);
      await tester.pumpAndSettle();

      expect(find.widgetWithText(AppBar, 'Edit job'), findsOneWidget);
      // Form pre-filled with the job; the first field is the title
      expect(find.text('Flutter Developer'), findsOneWidget);
      await tester.enterText(
        find.byType(TextFormField).first,
        'Senior Flutter Developer',
      );
      // Leave the field, otherwise it scrolls itself back into view
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      final save = find.text('Save changes');
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();

      expect(fakes.jobs.updates.single, ('1', 'Senior Flutter Developer'));
    });

    testWidgets('[$name] recruiter Candidates tab: filter + quick reject', (
      tester,
    ) async {
      final fakes = await _pumpApp(tester, size, _recruiter);

      await tester.tap(find.text('Candidates').last);
      await tester.pumpAndSettle();
      expect(find.text('2 candidates · best AI match first'), findsOneWidget);

      // Status filter
      final interview = find.widgetWithText(ChoiceChip, 'Interview');
      await tester.ensureVisible(interview); // horizontal chip row
      await tester.pumpAndSettle();
      await tester.tap(interview);
      await tester.pumpAndSettle();
      expect(find.text('Omar Idrissi'), findsOneWidget);
      expect(find.text('Sara El Amrani'), findsNothing);

      // Quick action: reject Omar without opening the details
      await tester.tap(find.byTooltip('Quick actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reject'));
      await tester.pumpAndSettle();
      expect(fakes.applications.moves.single, (
        'r2',
        ApplicationStatus.rejected,
      ));
    });

    testWidgets('[$name] admin dashboard -> users: filter + suspend', (
      tester,
    ) async {
      final fakes = await _pumpApp(tester, size, _admin);

      // Admins land on their own dashboard
      expect(find.text('Admin dashboard'), findsOneWidget);
      expect(find.text('128'), findsOneWidget);
      expect(find.text('67%'), findsOneWidget);
      expect(find.text('New accounts'), findsOneWidget);

      final allUsers = find.text('All users');
      await tester.ensureVisible(allUsers);
      await tester.tap(allUsers);
      await tester.pumpAndSettle();
      expect(find.text('Candidates, recruiters and admins.'), findsOneWidget);
      expect(find.text('Sara El Amrani'), findsOneWidget);
      // Admin accounts have no actions menu
      expect(find.byTooltip('Actions for Boss Admin'), findsNothing);

      // Role filter (chips scroll sideways on phones)
      final recruiters = find.widgetWithText(ChoiceChip, 'Recruiters');
      await tester.ensureVisible(recruiters);
      await tester.pumpAndSettle();
      await tester.tap(recruiters);
      await tester.pumpAndSettle();
      expect(find.text('Sara El Amrani'), findsNothing);
      expect(find.text('Youssef Benali'), findsOneWidget);
      final allRoles = find.widgetWithText(ChoiceChip, 'All roles');
      await tester.ensureVisible(allRoles);
      await tester.pumpAndSettle();
      await tester.tap(allRoles);
      await tester.pumpAndSettle();

      // Suspend Sara (with confirmation)
      await tester.tap(find.byTooltip('Actions for Sara El Amrani'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Suspend'));
      await tester.pumpAndSettle();
      expect(find.text('Suspend Sara El Amrani?'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Suspend'));
      await tester.pumpAndSettle();
      expect(fakes.admin.calls, contains('suspend:u1:true'));
      // The red tag on the row (the filter chip has the same word)
      expect(find.widgetWithText(JobTag, 'Suspended'), findsOneWidget);
    });

    testWidgets('[$name] admin jobs: close, imported jobs cannot be deleted', (
      tester,
    ) async {
      final fakes = await _pumpApp(tester, size, _admin);
      final allUsers = find.text('All users');
      await tester.ensureVisible(allUsers);
      await tester.tap(allUsers);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Jobs').last);
      await tester.pumpAndSettle();
      expect(find.text('Flutter Developer'), findsOneWidget);
      expect(find.text('Remote Backend Engineer'), findsOneWidget);

      // Imported job: close only (it would be imported again)
      await tester.tap(find.byTooltip('Actions for Remote Backend Engineer'));
      await tester.pumpAndSettle();
      expect(find.text('Close job'), findsOneWidget);
      expect(find.text('Delete'), findsNothing);
      await tester.tapAt(const Offset(5, 5)); // close the menu
      await tester.pumpAndSettle();

      // Close the internal job
      await tester.tap(find.byTooltip('Actions for Flutter Developer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Close job'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Close job'));
      await tester.pumpAndSettle();
      expect(fakes.admin.calls, contains('job-status:j1:closed'));
      expect(find.text('Closed by admin'), findsOneWidget);

      // Delete it
      await tester.pump(const Duration(seconds: 4)); // toast
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Actions for Flutter Developer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete forever'));
      await tester.pumpAndSettle();
      expect(fakes.admin.calls, contains('delete-job:j1'));
      expect(find.text('Flutter Developer'), findsNothing);
    });

    testWidgets('[$name] candidate cannot open the admin pages', (
      tester,
    ) async {
      await _pumpApp(tester, size, _candidate);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(MaterialApp)),
      );
      container.read(routerProvider).go('/admin/users');
      await tester.pumpAndSettle();
      expect(find.text('Candidates, recruiters and admins.'), findsNothing);
      expect(find.text('Hi Sara, jobs for you'), findsOneWidget);
    });

    testWidgets('[$name] admin review queue: approve and reject jobs', (
      tester,
    ) async {
      final fakes = await _pumpApp(tester, size, _admin);

      // Dashboard banner -> review queue
      expect(find.text('2 jobs are waiting for your review'), findsOneWidget);
      await tester.tap(find.text('Review now'));
      await tester.pumpAndSettle();
      expect(fakes.admin.calls.last, 'jobs:null:pending');
      expect(find.text('DevOps Engineer'), findsOneWidget);
      expect(find.text('Flutter Developer'), findsNothing); // already live

      // Full post before deciding
      final scam = find.text('Earn 5000 MAD a day from home');
      await tester.ensureVisible(scam);
      await tester.pumpAndSettle();
      await tester.tap(scam);
      await tester.pumpAndSettle();
      expect(find.text('Send us 200 MAD to start.'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Reject'));
      await tester.pumpAndSettle();

      // Reason is required, quick reasons fill it
      await tester.tap(find.text('Reject job'));
      await tester.pumpAndSettle();
      expect(
        find.text('Explain the reason (5 characters or more)'),
        findsOneWidget,
      );
      await tester.tap(find.text('Looks like spam or a scam'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reject job'));
      await tester.pumpAndSettle();
      expect(
        fakes.admin.calls,
        contains('reject:j4:Looks like spam or a scam'),
      );
      expect(find.text('Earn 5000 MAD a day from home'), findsNothing);

      // One-tap approve from the row
      await tester.pump(const Duration(seconds: 4)); // toast
      await tester.pumpAndSettle();
      final approve = find.widgetWithText(ElevatedButton, 'Approve');
      await tester.ensureVisible(approve);
      await tester.tap(approve);
      await tester.pumpAndSettle();
      expect(fakes.admin.calls, contains('approve:j3'));
      expect(find.text('Nothing to review'), findsOneWidget);

      // "Live" filter shows the approved job
      final live = find.widgetWithText(ChoiceChip, 'Live');
      await tester.ensureVisible(live);
      await tester.pumpAndSettle();
      await tester.tap(live);
      await tester.pumpAndSettle();
      expect(find.text('DevOps Engineer'), findsOneWidget);
    });

    testWidgets('[$name] recruiter sees the review status of a job', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Job job(String moderation) => Job.fromJson({
        'id': 'x',
        'title': 'T',
        'company': 'C',
        'location': 'L',
        'description': 'D',
        'status': 'open',
        'moderation': moderation,
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                JobStatusTag.of(job('pending')),
                JobStatusTag.of(job('rejected')),
                JobStatusTag.of(job('approved')),
              ],
            ),
          ),
        ),
      );
      expect(find.text('In review'), findsOneWidget);
      expect(find.text('Not approved'), findsOneWidget);
      expect(find.text('Open'), findsOneWidget);
    });
  }
}
