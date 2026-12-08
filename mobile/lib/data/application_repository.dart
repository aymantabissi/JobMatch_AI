import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dio_client.dart';
import '../models/application.dart';
import '../models/candidate_profile.dart';

final applicationRepositoryProvider = Provider<ApplicationRepository>((ref) {
  return ApplicationRepository(ref.read(dioProvider));
});

/// Calls for the apply lifecycle (candidate + recruiter).
class ApplicationRepository {
  final Dio dio;

  ApplicationRepository(this.dio);

  Application _one(dynamic data) {
    final app = data is Map ? data['application'] : null;
    if (app is! Map) throw Exception('Réponse serveur invalide.');
    return Application.fromJson(Map<String, dynamic>.from(app));
  }

  List<Application> _many(dynamic data) {
    final list = data is Map ? data['applications'] : null;
    if (list is! List) return const [];
    return list
        .whereType<Map>()
        .map((e) => Application.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  ApplicationDetail _detail(dynamic data) {
    final raw = data is Map ? data['allowedTransitions'] : null;
    final allowed = raw is List
        ? raw.map((e) => ApplicationStatus.fromApi(e.toString())).toList()
        : <ApplicationStatus>[];
    final profile = data is Map && data['profile'] is Map
        ? CandidateProfile.fromJson(Map<String, dynamic>.from(data['profile']))
        : null;
    return ApplicationDetail(_one(data), allowed, profile);
  }

  // ---------- Candidate ----------

  Future<Application> apply(String jobId, {String coverLetter = ''}) async {
    final response = await dio.post(
      '/jobs/$jobId/apply',
      data: {'coverLetter': coverLetter},
    );
    return _one(response.data);
  }

  Future<List<Application>> mine() async {
    final response = await dio.get('/applications/me');
    return _many(response.data);
  }

  Future<Application> withdraw(String applicationId) async {
    final response = await dio.patch('/applications/$applicationId/withdraw');
    return _one(response.data);
  }

  // ---------- Both ----------

  Future<ApplicationDetail> getById(String applicationId) async {
    final response = await dio.get('/applications/$applicationId');
    return _detail(response.data);
  }

  /// Temporary (5 min) URL to open the CV sent with this application.
  Future<String> cvLink(String applicationId) async {
    final response = await dio.get('/applications/$applicationId/cv-link');
    return (response.data as Map)['url'].toString();
  }

  // ---------- Recruiter ----------

  Future<List<Application>> forJob(String jobId) async {
    final response = await dio.get('/jobs/$jobId/applications');
    return _many(response.data);
  }

  Future<ApplicationDetail> updateStatus(
    String applicationId,
    ApplicationStatus status, {
    String note = '',
  }) async {
    final response = await dio.patch(
      '/applications/$applicationId/status',
      data: {'status': status.apiValue, 'note': note},
    );
    return _detail(response.data);
  }
}
