import 'job.dart';

/// A job bookmarked by the candidate.
class SavedJob {
  final Job job;
  final DateTime? savedAt;

  const SavedJob({required this.job, this.savedAt});

  factory SavedJob.fromJson(Map<String, dynamic> json) => SavedJob(
        job: Job.fromJson(Map<String, dynamic>.from(json['job'] as Map)),
        savedAt:
            DateTime.tryParse(json['savedAt']?.toString() ?? '')?.toLocal(),
      );

  /// "Saved today" / "Saved 3 days ago"
  String get savedLabel {
    if (savedAt == null) return 'Saved';
    final days = DateTime.now().difference(savedAt!).inDays;
    if (days <= 0) return 'Saved today';
    if (days == 1) return 'Saved yesterday';
    return 'Saved $days days ago';
  }
}
