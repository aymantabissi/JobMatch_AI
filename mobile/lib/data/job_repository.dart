import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dio_client.dart';
import '../models/job.dart';
import '../models/recommendation.dart';


//Kay3ti instance dyal JobRepository mrbouta b dioProvider 
//(l-client HTTP li fih base URL w l-interceptor li kay7ett l-token automatiquement).
final jobRepositoryProvider = Provider<JobRepository>((ref) {
  return JobRepository(ref.read(dioProvider));
});

/// Calls to /api/jobs
class JobRepository {
  final Dio dio;

  JobRepository(this.dio);

  List<Job> _jobs(dynamic data) {
    final list = data is Map ? data['jobs'] : null;
    if (list is! List) return const [];
    return list
        .whereType<Map>()
        .map((e) => Job.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Job _job(dynamic data) {
    final job = data is Map ? data['job'] : null;
    if (job is! Map) throw Exception('Réponse serveur invalide.');
    return Job.fromJson(Map<String, dynamic>.from(job));
  }

  /// Public search. `where` = city, or "remote".
  /// For a logged-in candidate the backend adds match scores (token is sent
  /// automatically by the Dio interceptor).
  Future<JobSearchResult> search({String what = '', String where = ''}) async {
    final wantsRemote = where.trim().toLowerCase() == 'remote';

    final response = await dio.get(
      '/jobs',
      queryParameters: {
        if (what.isNotEmpty) 'q': what,
        if (where.isNotEmpty && !wantsRemote) 'location': where,
        if (wantsRemote) 'remote': 'true',
      },
    );
    final data = response.data;
    return JobSearchResult(
      _jobs(data),
      data is Map ? data['matching']?.toString() : null,
    );
  }

  /// Candidate: "Recommended for you" (best matches not applied to yet).
  Future<RecommendationsResult> recommendations({int limit = 10}) async {
    final response = await dio.get(
      '/recommendations',
      queryParameters: {'limit': limit},
    );
    final data = response.data is Map ? response.data as Map : const {};
    final list = data['recommendations'];

    return RecommendationsResult(
      list is List
          ? list
              .whereType<Map>()
              .where((e) => e['job'] is Map)
              .map((e) => Recommendation.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
      data['matching']?.toString(),
    );
  }

  Future<Job> getById(String id) async {
    final response = await dio.get('/jobs/$id');
    return _job(response.data);
  }

  /// Recruiter: all my jobs (open, closed, draft).
  Future<List<Job>> myJobs() async {
    final response = await dio.get('/jobs/mine');
    return _jobs(response.data);
  }

  /// Recruiter: publish a job.
  Future<Job> create({
    required String title,
    required String location,
    required String description,
    required String type,
    required bool remote,
    String salary = '',
    List<String> requirements = const [],
    List<String> skills = const [],
  }) async {
    final response = await dio.post(
      '/jobs',
      data: {
        'title': title,
        'location': location,
        'description': description,
        'type': type,
        'remote': remote,
        'salary': salary,
        'requirements': requirements,
        'skills': skills,
      },
    );
    return _job(response.data);
  }

  /// Recruiter: open / close a job.
  Future<Job> setStatus(String id, String status) async {
    final response = await dio.patch('/jobs/$id', data: {'status': status});
    return _job(response.data);
  }

  /// Recruiter: edit a job (same fields as [create]).
  Future<Job> update(
    String id, {
    required String title,
    required String location,
    required String description,
    required String type,
    required bool remote,
    String salary = '',
    List<String> requirements = const [],
    List<String> skills = const [],
  }) async {
    final response = await dio.patch(
      '/jobs/$id',
      data: {
        'title': title,
        'location': location,
        'description': description,
        'type': type,
        'remote': remote,
        'salary': salary,
        'requirements': requirements,
        'skills': skills,
      },
    );
    return _job(response.data);
  }
}
