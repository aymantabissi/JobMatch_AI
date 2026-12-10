/// Result of GET /api/jobs.
class JobSearchResult {
  final List<Job> jobs;

  /// For a logged-in candidate: "ok", "incomplete-profile" (no skills yet)
  /// or "unavailable" (ai-service down). Null for visitors.
  final String? matching;

  const JobSearchResult(this.jobs, [this.matching]);

  bool get needsProfile => matching == 'incomplete-profile';
  bool get matchingUnavailable => matching == 'unavailable';
}

class Job {
  final String id;
  final String title;
  final String company;
  final String location;
  final String salary;
  final String type; // Full-time, Part-time, Internship, Contract
  final bool remote;
  final int postedDaysAgo;
  final bool easyApply;
  final int? matchScore; // 0-100, only for a logged-in candidate
  final List<String> matchedSkills; // job skills the candidate has
  final List<String> missingSkills; // job skills the candidate doesn't have
  final String description;
  final List<String> requirements;
  final List<String> skills;
  final String status; // draft, open, closed

  /// "internal" = posted in JobMatch, otherwise imported from an API
  /// ("remotive", "jooble") and the candidate applies on [externalUrl].
  final String source;
  final String? externalUrl;
  final String companyLogo;

  // Recruiter-side stats
  final int applicants;

  /// Closed by a JobMatch admin (moderation): the recruiter can't reopen it.
  final bool blockedByAdmin;

  /// Anti-spam review: pending (waiting for an admin), approved, rejected.
  final String moderation;
  final String rejectionReason;

  const Job({
    required this.id,
    required this.title,
    required this.company,
    required this.location,
    required this.salary,
    required this.type,
    this.remote = false,
    required this.postedDaysAgo,
    this.easyApply = true,
    this.matchScore,
    this.matchedSkills = const [],
    this.missingSkills = const [],
    required this.description,
    required this.requirements,
    this.skills = const [],
    this.status = 'open',
    this.source = 'internal',
    this.externalUrl,
    this.companyLogo = '',
    this.applicants = 0,
    this.blockedByAdmin = false,
    this.moderation = 'approved',
    this.rejectionReason = '',
  });

  static const types = ['Full-time', 'Part-time', 'Internship', 'Contract'];

  factory Job.fromJson(Map<String, dynamic> json) {
    // postedAt = date on the original site (imported jobs); fallback createdAt
    final created = DateTime.tryParse(
      (json['postedAt'] ?? json['createdAt'])?.toString() ?? '',
    );
    final source = json['source']?.toString() ?? 'internal';

    List<String> strings(dynamic value) =>
        value is List ? value.map((e) => e.toString()).toList() : const [];

    return Job(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      title: json['title']?.toString() ?? '',
      company: json['company']?.toString() ?? '',
      location: json['location']?.toString() ?? '',
      salary: json['salary']?.toString() ?? '',
      type: json['type']?.toString() ?? 'Full-time',
      remote: json['remote'] == true,
      postedDaysAgo: created == null
          ? 0
          : DateTime.now().difference(created.toLocal()).inDays,
      matchScore: (json['matchScore'] as num?)?.toInt(),
      matchedSkills: strings(json['matchedSkills']),
      missingSkills: strings(json['missingSkills']),
      description: json['description']?.toString() ?? '',
      requirements: strings(json['requirements']),
      skills: strings(json['skills']),
      status: json['status']?.toString() ?? 'open',
      source: source,
      externalUrl: json['externalUrl']?.toString(),
      companyLogo: json['companyLogo']?.toString() ?? '',
      easyApply: source == 'internal',
      applicants: (json['applicantsCount'] as num?)?.toInt() ?? 0,
      blockedByAdmin: json['blockedByAdmin'] == true,
      moderation: json['moderation']?.toString() ?? 'approved',
      rejectionReason: json['rejectionReason']?.toString() ?? '',
    );
  }

  bool get active => status == 'open';

  /// Waiting for the JobMatch team: candidates can't see it yet.
  bool get pendingReview => moderation == 'pending';

  /// Refused by the JobMatch team ([rejectionReason] says why).
  bool get rejected => moderation == 'rejected';

  bool get isExternal => source != 'internal';

  /// Name shown in "via Remotive" (attribution required by the API terms).
  String get sourceLabel => switch (source) {
    'remotive' => 'Remotive',
    'jooble' => 'Jooble',
    _ => 'JobMatch',
  };

  String get postedLabel {
    if (postedDaysAgo == 0) return 'Posted today';
    if (postedDaysAgo == 1) return 'Posted 1 day ago';
    if (postedDaysAgo > 30) return 'Posted 30+ days ago';
    return 'Posted $postedDaysAgo days ago';
  }

  String get companyInitial => company.isEmpty ? '?' : company[0].toUpperCase();
}
