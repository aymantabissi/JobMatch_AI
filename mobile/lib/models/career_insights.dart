/// AI career advice ("Improve my profile"), computed by the ai-service from
/// the candidate profile and the open jobs (GET /api/profile/me/insights).
class CareerInsights {
  /// False: no skills / text yet, only the checklist is meaningful.
  final bool enoughProfile;
  final int profileScore; // 0-100
  final List<ProfileTip> checklist;

  final int jobsAnalysed;
  final int relevantJobs; // jobs that fit the candidate
  final int? averageScore; // average match on those jobs
  final int strongMatches; // 70%+ matches

  /// Skills to learn, most useful first.
  final List<SkillGap> skillGaps;

  /// Skills the candidate has that the fitting jobs ask for.
  final List<({String skill, int jobs})> strengths;

  const CareerInsights({
    this.enoughProfile = false,
    this.profileScore = 0,
    this.checklist = const [],
    this.jobsAnalysed = 0,
    this.relevantJobs = 0,
    this.averageScore,
    this.strongMatches = 0,
    this.skillGaps = const [],
    this.strengths = const [],
  });

  /// Checklist items still to do.
  List<ProfileTip> get todo => checklist.where((t) => !t.done).toList();

  factory CareerInsights.fromJson(Map<String, dynamic> json) {
    int n(dynamic v) => (v as num?)?.toInt() ?? 0;
    List<Map<String, dynamic>> maps(dynamic v) => v is List
        ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : const [];

    return CareerInsights(
      enoughProfile: json['enoughProfile'] == true,
      profileScore: n(json['profileScore']),
      checklist: maps(json['checklist']).map(ProfileTip.fromJson).toList(),
      jobsAnalysed: n(json['jobsAnalysed']),
      relevantJobs: n(json['relevantJobs']),
      averageScore: (json['averageScore'] as num?)?.toInt(),
      strongMatches: n(json['strongMatches']),
      skillGaps: maps(json['skillGaps']).map(SkillGap.fromJson).toList(),
      strengths: [
        for (final s in maps(json['strengths']))
          (skill: s['skill']?.toString() ?? '', jobs: n(s['jobs'])),
      ],
    );
  }
}

/// One line of the profile checklist.
class ProfileTip {
  final String
  key; // headline, skills, experience, education, about, location, cv
  final String label;
  final bool done;
  final int points;
  final String tip;

  const ProfileTip({
    required this.key,
    required this.label,
    required this.done,
    required this.points,
    required this.tip,
  });

  factory ProfileTip.fromJson(Map<String, dynamic> json) => ProfileTip(
    key: json['key']?.toString() ?? '',
    label: json['label']?.toString() ?? '',
    done: json['done'] == true,
    points: (json['points'] as num?)?.toInt() ?? 0,
    tip: json['tip']?.toString() ?? '',
  );
}

/// A skill the fitting jobs ask for and the candidate doesn't list,
/// with the gain measured by re-running the matching with it.
class SkillGap {
  final String skill;
  final int jobs; // fitting jobs asking for it
  final int share; // % of the fitting jobs
  final int averageGain; // match points won on those jobs
  final int newStrongMatches; // jobs that would reach 70%+
  final List<String> exampleJobs;

  const SkillGap({
    required this.skill,
    required this.jobs,
    required this.share,
    required this.averageGain,
    required this.newStrongMatches,
    this.exampleJobs = const [],
  });

  factory SkillGap.fromJson(Map<String, dynamic> json) {
    int n(dynamic v) => (v as num?)?.toInt() ?? 0;
    return SkillGap(
      skill: json['skill']?.toString() ?? '',
      jobs: n(json['jobs']),
      share: n(json['share']),
      averageGain: n(json['averageGain']),
      newStrongMatches: n(json['newStrongMatches']),
      exampleJobs: json['exampleJobs'] is List
          ? (json['exampleJobs'] as List).map((e) => '$e').toList()
          : const [],
    );
  }
}
