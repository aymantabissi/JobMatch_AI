import 'application.dart';

int _n(dynamic v) => (v as num?)?.toInt() ?? 0;
Map<String, dynamic> _map(dynamic v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<String> _strings(dynamic v) =>
    v is List ? v.map((e) => '$e').toList() : const [];
DateTime? _date(dynamic v) =>
    v == null ? null : DateTime.tryParse('$v')?.toLocal();

/// Numbers for the admin dashboard (GET /api/admin/stats).
class AdminStats {
  final int users;
  final int candidates;
  final int recruiters;
  final int admins;
  final int suspended;
  final int unverified;
  final int twoFactor;
  final int newUsersThisWeek;

  final int jobs;
  final int internalJobs;
  final int externalJobs;
  final int openJobs;
  final int closedJobs;
  final int pendingJobs; // waiting for an admin review

  final int applications;
  final int newApplicationsThisWeek;
  final Map<ApplicationStatus, int> pipeline;
  final int? averageMatchScore;

  /// Sign-ups per day, oldest first (14 days).
  final List<({DateTime day, int count})> signups;
  final List<AdminUser> recentUsers;

  const AdminStats({
    this.users = 0,
    this.candidates = 0,
    this.recruiters = 0,
    this.admins = 0,
    this.suspended = 0,
    this.unverified = 0,
    this.twoFactor = 0,
    this.newUsersThisWeek = 0,
    this.jobs = 0,
    this.internalJobs = 0,
    this.externalJobs = 0,
    this.openJobs = 0,
    this.closedJobs = 0,
    this.pendingJobs = 0,
    this.applications = 0,
    this.newApplicationsThisWeek = 0,
    this.pipeline = const {},
    this.averageMatchScore,
    this.signups = const [],
    this.recentUsers = const [],
  });

  factory AdminStats.fromJson(Map<String, dynamic> json) {
    final u = _map(json['users']);
    final j = _map(json['jobs']);
    final a = _map(json['applications']);
    final byStatus = _map(a['byStatus']);

    return AdminStats(
      users: _n(u['total']),
      candidates: _n(u['candidates']),
      recruiters: _n(u['recruiters']),
      admins: _n(u['admins']),
      suspended: _n(u['suspended']),
      unverified: _n(u['unverified']),
      twoFactor: _n(u['twoFactor']),
      newUsersThisWeek: _n(u['newThisWeek']),
      jobs: _n(j['total']),
      internalJobs: _n(j['internal']),
      externalJobs: _n(j['external']),
      openJobs: _n(j['open']),
      closedJobs: _n(j['closed']),
      pendingJobs: _n(j['pending']),
      applications: _n(a['total']),
      newApplicationsThisWeek: _n(a['newThisWeek']),
      pipeline: {
        for (final e in byStatus.entries)
          ApplicationStatus.fromApi(e.key): _n(e.value),
      },
      averageMatchScore: (a['averageMatchScore'] as num?)?.round(),
      signups: [
        for (final s in (json['signups'] as List? ?? const []).whereType<Map>())
          (
            day: DateTime.tryParse('${s['date']}') ?? DateTime.now(),
            count: _n(s['count']),
          ),
      ],
      recentUsers: [
        for (final e
            in (json['recentUsers'] as List? ?? const []).whereType<Map>())
          AdminUser.fromJson(Map<String, dynamic>.from(e)),
      ],
    );
  }
}

/// A user account as the admin sees it.
class AdminUser {
  final String id;
  final String fullName;
  final String email;
  final String role; // candidate, recruiter, admin
  final String? companyName;
  final bool emailVerified;
  final bool twoFactorEnabled;
  final bool suspended;
  final DateTime? createdAt;
  final DateTime? lastLoginAt;
  final int jobsCount; // recruiters
  final int applicationsCount; // candidates

  const AdminUser({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    this.companyName,
    this.emailVerified = true,
    this.twoFactorEnabled = false,
    this.suspended = false,
    this.createdAt,
    this.lastLoginAt,
    this.jobsCount = 0,
    this.applicationsCount = 0,
  });

  bool get isAdmin => role == 'admin';

  factory AdminUser.fromJson(Map<String, dynamic> json) => AdminUser(
    id: '${json['id'] ?? json['_id'] ?? ''}',
    fullName: json['fullName']?.toString() ?? '',
    email: json['email']?.toString() ?? '',
    role: json['role']?.toString() ?? 'candidate',
    companyName: json['companyName']?.toString(),
    emailVerified: json['emailVerified'] != false,
    twoFactorEnabled: json['twoFactorEnabled'] == true,
    suspended: json['suspended'] == true,
    createdAt: _date(json['createdAt']),
    lastLoginAt: _date(json['lastLoginAt']),
    jobsCount: _n(json['jobsCount']),
    applicationsCount: _n(json['applicationsCount']),
  );
}

/// A job post as the admin sees it (moderation list).
class AdminJob {
  final String id;
  final String title;
  final String company;
  final String location;
  final String source; // internal, remotive, jooble
  final String status; // open, closed, draft
  final bool blockedByAdmin;
  final String moderation; // pending, approved, rejected
  final String rejectionReason;

  // Full content, to judge the post
  final String type;
  final bool remote;
  final String salary;
  final String description;
  final List<String> requirements;
  final List<String> skills;
  final String? externalUrl;
  final int applicants;
  final DateTime? postedAt;
  final String? recruiterName;
  final String? recruiterEmail;

  const AdminJob({
    required this.id,
    required this.title,
    required this.company,
    required this.location,
    this.source = 'internal',
    this.status = 'open',
    this.blockedByAdmin = false,
    this.moderation = 'approved',
    this.rejectionReason = '',
    this.type = '',
    this.remote = false,
    this.salary = '',
    this.description = '',
    this.requirements = const [],
    this.skills = const [],
    this.externalUrl,
    this.applicants = 0,
    this.postedAt,
    this.recruiterName,
    this.recruiterEmail,
  });

  bool get internal => source == 'internal';
  bool get open => status == 'open';
  bool get pendingReview => moderation == 'pending';
  bool get rejected => moderation == 'rejected';

  factory AdminJob.fromJson(Map<String, dynamic> json) {
    final recruiter = _map(json['recruiter']);
    return AdminJob(
      id: '${json['id'] ?? json['_id'] ?? ''}',
      title: json['title']?.toString() ?? '',
      company: json['company']?.toString() ?? '',
      location: json['location']?.toString() ?? '',
      source: json['source']?.toString() ?? 'internal',
      status: json['status']?.toString() ?? 'open',
      blockedByAdmin: json['blockedByAdmin'] == true,
      moderation: json['moderation']?.toString() ?? 'approved',
      rejectionReason: json['rejectionReason']?.toString() ?? '',
      type: json['type']?.toString() ?? '',
      remote: json['remote'] == true,
      salary: json['salary']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      requirements: _strings(json['requirements']),
      skills: _strings(json['skills']),
      externalUrl: json['externalUrl']?.toString(),
      applicants: _n(json['applicantsCount']),
      postedAt: _date(json['postedAt']),
      recruiterName: recruiter['fullName']?.toString(),
      recruiterEmail: recruiter['email']?.toString(),
    );
  }
}

/// One page of a list (users or jobs).
class AdminPage<T> {
  final List<T> items;
  final int total;
  final int page;
  final int pages;

  const AdminPage({
    this.items = const [],
    this.total = 0,
    this.page = 1,
    this.pages = 1,
  });
}
