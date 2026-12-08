import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dio_client.dart';
import '../models/application.dart';
import '../models/recruiter_stats.dart';

final recruiterRepositoryProvider = Provider<RecruiterRepository>((ref) {
  return RecruiterRepository(ref.read(dioProvider));
});

/// Calls to /api/recruiter (dashboard + all applicants).
class RecruiterRepository {
  final Dio dio;

  RecruiterRepository(this.dio);

  Future<RecruiterStats> stats() async {
    final response = await dio.get('/recruiter/stats');
    return RecruiterStats.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  /// All applicants of all my jobs, best match first.
  Future<List<Application>> applications({
    ApplicationStatus? status,
    String? jobId,
  }) async {
    final response = await dio.get(
      '/recruiter/applications',
      queryParameters: {
        if (status != null) 'status': status.apiValue,
        'job': ?jobId,
      },
    );
    final list = response.data is Map
        ? (response.data as Map)['applications']
        : null;
    if (list is! List) return const [];
    return list
        .whereType<Map>()
        .map((e) => Application.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }
}
