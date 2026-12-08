import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/saved_job_repository.dart';
import '../models/job.dart';
import '../models/saved_job.dart';
import 'auth_provider.dart';

/// Candidate's saved jobs. The list changes immediately when a job is
/// (un)saved ("optimistic update"), then the server call confirms it.
class SavedJobsNotifier extends AsyncNotifier<List<SavedJob>> {
  @override
  Future<List<SavedJob>> build() =>
      ref.read(savedJobRepositoryProvider).list();

  bool isSaved(String jobId) =>
      (state.value ?? const []).any((s) => s.job.id == jobId);

  /// Saves or unsaves [job]. Returns true if the job is now saved.
  Future<bool> toggle(Job job) async {
    final before = state.value ?? const <SavedJob>[];
    final wasSaved = before.any((s) => s.job.id == job.id);
    final repo = ref.read(savedJobRepositoryProvider);

    // 1. Update the screen right away
    state = AsyncData(
      wasSaved
          ? before.where((s) => s.job.id != job.id).toList()
          : [SavedJob(job: job, savedAt: DateTime.now()), ...before],
    );

    // 2. Tell the server; undo if it fails
    try {
      wasSaved ? await repo.unsave(job.id) : await repo.save(job.id);
      return !wasSaved;
    } catch (_) {
      state = AsyncData(before);
      rethrow;
    }
  }
}

final savedJobsProvider =
    AsyncNotifierProvider.autoDispose<SavedJobsNotifier, List<SavedJob>>(
  SavedJobsNotifier.new,
);

/// Ids of the saved jobs (empty for visitors: they can't save).
final savedJobIdsProvider = Provider.autoDispose<Set<String>>((ref) {
  final loggedIn = ref.watch(authProvider.select((s) => s.user != null));
  if (!loggedIn) return const {};
  final saved = ref.watch(savedJobsProvider).value ?? const <SavedJob>[];
  return {for (final s in saved) s.job.id};
});
