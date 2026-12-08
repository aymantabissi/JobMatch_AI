import 'application.dart';

/// Numbers for the recruiter dashboard (GET /api/recruiter/stats).
class RecruiterStats {
  final int openJobs;
  final int closedJobs;
  final int totalJobs;
  final int activeApplicants;
  final int newThisWeek;

  /// Number of applications in each status.
  final Map<ApplicationStatus, int> pipeline;

  /// 5 latest applications (with job and candidate).
  final List<Application> recent;

  const RecruiterStats({
    this.openJobs = 0,
    this.closedJobs = 0,
    this.totalJobs = 0,
    this.activeApplicants = 0,
    this.newThisWeek = 0,
    this.pipeline = const {},
    this.recent = const [],
  });

  int count(ApplicationStatus status) => pipeline[status] ?? 0;

  factory RecruiterStats.fromJson(Map<String, dynamic> json) {
    final jobs = json['jobs'] is Map ? json['jobs'] as Map : const {};
    final apps =
        json['applications'] is Map ? json['applications'] as Map : const {};
    final rawPipeline = apps['pipeline'] is Map ? apps['pipeline'] as Map : const {};
    int n(dynamic v) => (v as num?)?.toInt() ?? 0;

    return RecruiterStats(
      openJobs: n(jobs['open']),
      closedJobs: n(jobs['closed']),
      totalJobs: n(jobs['total']),
      activeApplicants: n(apps['active']),
      newThisWeek: n(apps['newThisWeek']),
      pipeline: {
        for (final e in rawPipeline.entries)
          ApplicationStatus.fromApi(e.key.toString()): n(e.value),
      },
      recent: json['recentApplications'] is List
          ? (json['recentApplications'] as List)
              .whereType<Map>()
              .map((e) => Application.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
    );
  }
}
