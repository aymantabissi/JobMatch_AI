import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dio_client.dart';
import '../models/saved_job.dart';

final savedJobRepositoryProvider = Provider<SavedJobRepository>((ref) {
  return SavedJobRepository(ref.read(dioProvider));
});

/// Calls to /api/saved-jobs (candidate bookmarks, stored on the server).
class SavedJobRepository {
  final Dio dio;

  SavedJobRepository(this.dio);

  Future<List<SavedJob>> list() async {
    final response = await dio.get('/saved-jobs');
    final list = response.data is Map ? (response.data as Map)['savedJobs'] : null;
    if (list is! List) return const [];
    return list
        .whereType<Map>()
        .where((e) => e['job'] is Map)
        .map((e) => SavedJob.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> save(String jobId) => dio.put('/saved-jobs/$jobId');

  Future<void> unsave(String jobId) => dio.delete('/saved-jobs/$jobId');
}
