import 'candidate_profile.dart';
import 'job.dart';

/// Same lifecycle as backend/src/utils/applicationStatus.js
enum ApplicationStatus {
  submitted('submitted', 'Applied'),
  inReview('in_review', 'Viewed by employer'),
  shortlisted('shortlisted', 'Shortlisted'),
  interview('interview', 'Interview'),
  offer('offer', 'Offer'),
  hired('hired', 'Hired'),
  rejected('rejected', 'Not selected'),
  withdrawn('withdrawn', 'Withdrawn');

  final String apiValue;
  final String label;

  const ApplicationStatus(this.apiValue, this.label);

  static ApplicationStatus fromApi(String? value) => values.firstWhere(
        (s) => s.apiValue == value,
        orElse: () => ApplicationStatus.submitted,
      );

  bool get isFinal => this == hired || this == rejected || this == withdrawn;
  bool get isActive => !isFinal;

  /// Statuses the recruiter can move to (same rules as the backend,
  /// backend/src/utils/applicationStatus.js). Used for quick actions.
  List<ApplicationStatus> get nextSteps => switch (this) {
        submitted => const [inReview, rejected],
        inReview => const [shortlisted, rejected],
        shortlisted => const [interview, rejected],
        interview => const [offer, rejected],
        offer => const [hired, rejected],
        _ => const [],
      };

  /// Label of the recruiter button that moves an application to this status.
  String get actionLabel => switch (this) {
        inReview => 'Mark as reviewed',
        shortlisted => 'Shortlist',
        interview => 'Invite to interview',
        offer => 'Make an offer',
        hired => 'Mark as hired',
        rejected => 'Reject',
        _ => label,
      };
}

class ApplicationEvent {
  final ApplicationStatus status;
  final String note;
  final DateTime? at;

  const ApplicationEvent({required this.status, this.note = '', this.at});

  factory ApplicationEvent.fromJson(Map<String, dynamic> json) {
    return ApplicationEvent(
      status: ApplicationStatus.fromApi(json['status']?.toString()),
      note: json['note']?.toString() ?? '',
      at: DateTime.tryParse(json['at']?.toString() ?? '')?.toLocal(),
    );
  }
}

class Application {
  final String id;
  final ApplicationStatus status;
  final String coverLetter;

  /// CV sent with this application (snapshot at apply time), or null.
  final CvInfo? cv;
  final int? matchScore;
  final List<String> matchedSkills;
  final List<String> missingSkills;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final List<ApplicationEvent> history;

  /// Populated job (candidate side). May be null if only the id was sent.
  final Job? job;
  final String jobId;

  /// Populated candidate (recruiter side).
  final String candidateName;
  final String candidateEmail;

  /// Short profile summary (recruiter applicants list).
  final String candidateHeadline;
  final List<String> candidateSkills;

  const Application({
    required this.id,
    required this.status,
    required this.jobId,
    this.coverLetter = '',
    this.cv,
    this.matchScore,
    this.matchedSkills = const [],
    this.missingSkills = const [],
    this.createdAt,
    this.updatedAt,
    this.history = const [],
    this.job,
    this.candidateName = '',
    this.candidateEmail = '',
    this.candidateHeadline = '',
    this.candidateSkills = const [],
  });

  factory Application.fromJson(Map<String, dynamic> json) {
    final rawJob = json['job'];
    final rawCandidate = json['candidate'];
    final summary = json['candidateProfile'];

    final job =
        rawJob is Map ? Job.fromJson(Map<String, dynamic>.from(rawJob)) : null;

    return Application(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      status: ApplicationStatus.fromApi(json['status']?.toString()),
      coverLetter: json['coverLetter']?.toString() ?? '',
      cv: CvInfo.fromJson(json['cv']),
      matchScore: (json['matchScore'] as num?)?.toInt(),
      matchedSkills: _strings(json['matchedSkills']),
      missingSkills: _strings(json['missingSkills']),
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '')?.toLocal(),
      updatedAt:
          DateTime.tryParse(json['updatedAt']?.toString() ?? '')?.toLocal(),
      history: json['history'] is List
          ? (json['history'] as List)
              .whereType<Map>()
              .map((e) => ApplicationEvent.fromJson(
                    Map<String, dynamic>.from(e),
                  ))
              .toList()
          : const [],
      job: job,
      jobId: job?.id ?? rawJob?.toString() ?? '',
      candidateName:
          rawCandidate is Map ? rawCandidate['fullName']?.toString() ?? '' : '',
      candidateEmail:
          rawCandidate is Map ? rawCandidate['email']?.toString() ?? '' : '',
      candidateHeadline:
          summary is Map ? summary['headline']?.toString() ?? '' : '',
      candidateSkills: summary is Map && summary['skills'] is List
          ? (summary['skills'] as List).map((e) => e.toString()).toList()
          : const [],
    );
  }

  String get candidateInitial =>
      candidateName.isEmpty ? '?' : candidateName[0].toUpperCase();
}

List<String> _strings(dynamic value) =>
    value is List ? value.map((e) => e.toString()).toList() : const [];

/// Application + candidate profile + statuses the recruiter can move it to.
class ApplicationDetail {
  final Application application;
  final List<ApplicationStatus> allowedTransitions;
  final CandidateProfile? profile;

  const ApplicationDetail(
    this.application,
    this.allowedTransitions, [
    this.profile,
  ]);
}
