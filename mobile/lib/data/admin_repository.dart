import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dio_client.dart';
import '../models/admin.dart';

final adminRepositoryProvider = Provider<AdminRepository>((ref) {
  return AdminRepository(ref.read(dioProvider));
});

/// Filters of the users list.
typedef AdminUserQuery = ({String q, String? role, String? status, int page});

/// Filters of the jobs list.
/// moderation: pending (review queue), approved, rejected, or null = all.
typedef AdminJobQuery = ({
  String q,
  String? source,
  String? status,
  String? moderation,
  int page,
});

/// Calls to /api/admin (admins only).
class AdminRepository {
  final Dio dio;

  AdminRepository(this.dio);

  Future<AdminStats> stats() async {
    final response = await dio.get('/admin/stats');
    return AdminStats.fromJson(Map<String, dynamic>.from(response.data as Map));
  }

  Future<AdminPage<AdminUser>> users(AdminUserQuery query) async {
    final response = await dio.get(
      '/admin/users',
      queryParameters: {
        if (query.q.trim().isNotEmpty) 'q': query.q.trim(),
        'role': ?query.role,
        'status': ?query.status,
        'page': query.page,
      },
    );
    return _page(response.data, 'users', AdminUser.fromJson);
  }

  /// Suspend (true) or reactivate (false). Returns the updated user and,
  /// for a recruiter, how many of their open jobs were closed.
  Future<(AdminUser, int)> setSuspended(String id, bool suspended) async {
    final response = await dio.patch(
      '/admin/users/$id',
      data: {'suspended': suspended},
    );
    final data = Map<String, dynamic>.from(response.data as Map);
    return (
      AdminUser.fromJson(Map<String, dynamic>.from(data['user'] as Map)),
      (data['jobsClosed'] as num?)?.toInt() ?? 0,
    );
  }

  Future<void> deleteUser(String id) => dio.delete('/admin/users/$id');

  Future<AdminPage<AdminJob>> jobs(AdminJobQuery query) async {
    final response = await dio.get(
      '/admin/jobs',
      queryParameters: {
        if (query.q.trim().isNotEmpty) 'q': query.q.trim(),
        'source': ?query.source,
        'status': ?query.status,
        'moderation': ?query.moderation,
        'page': query.page,
      },
    );
    return _page(response.data, 'jobs', AdminJob.fromJson);
  }

  /// "open" or "closed". A job closed here can't be reopened by its recruiter.
  Future<AdminJob> setJobStatus(String id, String status) async {
    final response = await dio.patch(
      '/admin/jobs/$id',
      data: {'status': status},
    );
    final data = Map<String, dynamic>.from(response.data as Map);
    return AdminJob.fromJson(Map<String, dynamic>.from(data['job'] as Map));
  }

  /// Internal jobs only (an imported job would be imported again).
  Future<void> deleteJob(String id) => dio.delete('/admin/jobs/$id');

  /// Review queue: the job goes live (matching candidates are notified).
  Future<AdminJob> approveJob(String id) async {
    final response = await dio.post('/admin/jobs/$id/approve');
    final data = Map<String, dynamic>.from(response.data as Map);
    return AdminJob.fromJson(Map<String, dynamic>.from(data['job'] as Map));
  }

  /// Review queue: refused, the recruiter sees [reason] and can fix the job.
  Future<AdminJob> rejectJob(String id, String reason) async {
    final response = await dio.post(
      '/admin/jobs/$id/reject',
      data: {'reason': reason},
    );
    final data = Map<String, dynamic>.from(response.data as Map);
    return AdminJob.fromJson(Map<String, dynamic>.from(data['job'] as Map));
  }

  AdminPage<T> _page<T>(
    dynamic body,
    String key,
    T Function(Map<String, dynamic>) parse,
  ) {
    final data = body is Map ? body : const {};
    final list = data[key] is List ? data[key] as List : const [];
    return AdminPage(
      items: [
        for (final e in list.whereType<Map>())
          parse(Map<String, dynamic>.from(e)),
      ],
      total: (data['total'] as num?)?.toInt() ?? 0,
      page: (data['page'] as num?)?.toInt() ?? 1,
      pages: (data['pages'] as num?)?.toInt() ?? 1,
    );
  }
}

final adminStatsProvider = FutureProvider.autoDispose<AdminStats>(
  (ref) => ref.read(adminRepositoryProvider).stats(),
);

final adminUsersProvider = FutureProvider.autoDispose
    .family<AdminPage<AdminUser>, AdminUserQuery>(
      (ref, query) => ref.read(adminRepositoryProvider).users(query),
    );

final adminJobsProvider = FutureProvider.autoDispose
    .family<AdminPage<AdminJob>, AdminJobQuery>(
      (ref, query) => ref.read(adminRepositoryProvider).jobs(query),
    );
