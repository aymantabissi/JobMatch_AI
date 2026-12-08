import 'job.dart';

/// A job recommended by the AI, with the reason shown on the card.
class Recommendation {
  final Job job;
  final String reason; // e.g. "You have 3 of 4 skills (React, Node.js) · Remote"

  const Recommendation({required this.job, this.reason = ''});

  factory Recommendation.fromJson(Map<String, dynamic> json) => Recommendation(
        job: Job.fromJson(Map<String, dynamic>.from(json['job'] as Map)),
        reason: json['reason']?.toString() ?? '',
      );
}

/// Result of GET /api/recommendations.
class RecommendationsResult {
  final List<Recommendation> items;

  /// "ok", "incomplete-profile" or "unavailable"
  final String? matching;

  const RecommendationsResult(this.items, [this.matching]);
}
