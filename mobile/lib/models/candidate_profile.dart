/// Public info about an uploaded CV (PDF).
class CvInfo {
  final String originalName;
  final int size; // bytes
  final DateTime? uploadedAt;

  const CvInfo({required this.originalName, required this.size, this.uploadedAt});

  static CvInfo? fromJson(dynamic json) {
    if (json is! Map) return null;
    return CvInfo(
      originalName: json['originalName']?.toString() ?? 'cv.pdf',
      size: (json['size'] as num?)?.toInt() ?? 0,
      uploadedAt:
          DateTime.tryParse(json['uploadedAt']?.toString() ?? '')?.toLocal(),
    );
  }

  /// "245 KB" / "1.2 MB"
  String get sizeLabel {
    if (size >= 1024 * 1024) {
      return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(size / 1024).ceil()} KB';
  }
}

class Experience {
  final String title;
  final String company;
  final String period;
  final String description;

  const Experience({
    required this.title,
    this.company = '',
    this.period = '',
    this.description = '',
  });

  factory Experience.fromJson(Map<String, dynamic> json) => Experience(
        title: json['title']?.toString() ?? '',
        company: json['company']?.toString() ?? '',
        period: json['period']?.toString() ?? '',
        description: json['description']?.toString() ?? '',
      );

  Map<String, dynamic> toJson() => {
        'title': title,
        'company': company,
        'period': period,
        'description': description,
      };
}

class Education {
  final String school;
  final String degree;
  final String period;

  const Education({required this.school, this.degree = '', this.period = ''});

  factory Education.fromJson(Map<String, dynamic> json) => Education(
        school: json['school']?.toString() ?? '',
        degree: json['degree']?.toString() ?? '',
        period: json['period']?.toString() ?? '',
      );

  Map<String, dynamic> toJson() => {
        'school': school,
        'degree': degree,
        'period': period,
      };
}

class CandidateProfile {
  final String headline;
  final String location;
  final String phone;
  final String about;
  final List<String> skills;
  final List<Experience> experience;
  final List<Education> education;
  final CvInfo? cv;

  const CandidateProfile({
    this.headline = '',
    this.location = '',
    this.phone = '',
    this.about = '',
    this.skills = const [],
    this.experience = const [],
    this.education = const [],
    this.cv,
  });

  static const empty = CandidateProfile();

  factory CandidateProfile.fromJson(Map<String, dynamic> json) {
    List<Map<String, dynamic>> maps(dynamic v) => v is List
        ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : const [];

    return CandidateProfile(
      headline: json['headline']?.toString() ?? '',
      location: json['location']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      about: json['about']?.toString() ?? '',
      skills: json['skills'] is List
          ? (json['skills'] as List).map((e) => e.toString()).toList()
          : const [],
      experience: maps(json['experience']).map(Experience.fromJson).toList(),
      education: maps(json['education']).map(Education.fromJson).toList(),
      cv: CvInfo.fromJson(json['cv']),
    );
  }

  /// Body for PUT /api/profile/me (the CV is uploaded separately).
  Map<String, dynamic> toJson() => {
        'headline': headline,
        'location': location,
        'phone': phone,
        'about': about,
        'skills': skills,
        'experience': experience.map((e) => e.toJson()).toList(),
        'education': education.map((e) => e.toJson()).toList(),
      };

  CandidateProfile copyWith({CvInfo? cv, bool clearCv = false}) =>
      CandidateProfile(
        headline: headline,
        location: location,
        phone: phone,
        about: about,
        skills: skills,
        experience: experience,
        education: education,
        cv: clearCv ? null : (cv ?? this.cv),
      );

  /// Checklist used for the "profile strength" indicator.
  Map<String, bool> get checklist => {
        'Headline': headline.isNotEmpty,
        'Location': location.isNotEmpty,
        'About you': about.isNotEmpty,
        '3+ skills': skills.length >= 3,
        'Experience': experience.isNotEmpty,
        'Education': education.isNotEmpty,
        'Resume (PDF)': cv != null,
      };

  /// 0.0 – 1.0
  double get completeness {
    final items = checklist.values;
    return items.where((v) => v).length / items.length;
  }
}
