import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dio_client.dart';
import '../models/candidate_profile.dart';
import '../models/career_insights.dart';

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository(ref.read(dioProvider));
});

/// Calls to /api/profile (candidate profile + CV).
class ProfileRepository {
  final Dio dio;

  ProfileRepository(this.dio);

  static const maxCvBytes = 5 * 1024 * 1024; // same limit as the backend

  CandidateProfile _profile(dynamic data) {
    final p = data is Map ? data['profile'] : null;
    if (p is! Map) throw Exception('Réponse serveur invalide.');
    return CandidateProfile.fromJson(Map<String, dynamic>.from(p));
  }

  Future<CandidateProfile> getMine() async {
    final response = await dio.get('/profile/me');
    return _profile(response.data);
  }

  Future<CandidateProfile> save(CandidateProfile profile) async {
    final response = await dio.put('/profile/me', data: profile.toJson());
    return _profile(response.data);
  }

  /// Only the skills (the rest of the profile is not touched).
  Future<CandidateProfile> saveSkills(List<String> skills) async {
    final response = await dio.put('/profile/me', data: {'skills': skills});
    return _profile(response.data);
  }

  /// AI career advice: what to improve, which skills to learn.
  Future<CareerInsights> insights() async {
    final response = await dio.get('/profile/me/insights');
    final data = response.data is Map ? response.data['insights'] : null;
    if (data is! Map) throw Exception('Réponse serveur invalide.');
    return CareerInsights.fromJson(Map<String, dynamic>.from(data));
  }

  /// Upload a PDF (bytes work on web and mobile).
  Future<CandidateProfile> uploadCv(Uint8List bytes, String fileName) async {
    final form = FormData.fromMap({
      'cv': MultipartFile.fromBytes(
        bytes,
        filename: fileName,
        contentType: DioMediaType('application', 'pdf'),
      ),
    });

    final response = await dio.post(
      '/profile/me/cv',
      data: form,
      options: Options(contentType: 'multipart/form-data'),
    );
    return _profile(response.data);
  }

  Future<CandidateProfile> deleteCv() async {
    final response = await dio.delete('/profile/me/cv');
    return _profile(response.data);
  }

  /// Reads my uploaded CV with the ai-service and returns what it found.
  /// Nothing is saved: the candidate chooses what to keep.
  Future<CandidateProfile> parseCv() async {
    final response = await dio.post(
      '/profile/me/cv/parse',
      // PDF analysis can take a few seconds
      options: Options(receiveTimeout: const Duration(seconds: 40)),
    );
    final suggestions = response.data is Map
        ? (response.data as Map)['suggestions']
        : null;
    if (suggestions is! Map) throw Exception('Réponse serveur invalide.');
    return CandidateProfile.fromJson(Map<String, dynamic>.from(suggestions));
  }

  /// Temporary (5 min) URL to open my CV in the browser.
  Future<String> myCvLink() async {
    final response = await dio.get('/profile/me/cv-link');
    return (response.data as Map)['url'].toString();
  }
}
