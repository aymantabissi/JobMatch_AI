import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/application_repository.dart';
import '../data/job_repository.dart';
import '../models/application.dart';
import '../models/job.dart';
import '../models/recommendation.dart';
import '../models/recruiter_stats.dart';
import '../data/recruiter_repository.dart';

/// Search query sent to GET /api/jobs
typedef JobQuery = ({String what, String where});

/// Job search results (+ match scores for a logged-in candidate).
final jobSearchProvider =
    FutureProvider.autoDispose.family<JobSearchResult, JobQuery>((ref, query) {
  return ref
      .read(jobRepositoryProvider)
      .search(what: query.what, where: query.where);
});

/// Candidate: "Recommended for you".
final recommendationsProvider =
    FutureProvider.autoDispose<RecommendationsResult>((ref) {
  return ref.read(jobRepositoryProvider).recommendations();
});

/// Candidate: my applications.
final myApplicationsProvider =
    FutureProvider.autoDispose<List<Application>>((ref) {
  return ref.read(applicationRepositoryProvider).mine();
});

/// Recruiter: my job posts.
final myJobsProvider = FutureProvider.autoDispose<List<Job>>((ref) {
  return ref.read(jobRepositoryProvider).myJobs();
});

/// Recruiter: dashboard numbers.
final recruiterStatsProvider = FutureProvider.autoDispose<RecruiterStats>((ref) {
  return ref.read(recruiterRepositoryProvider).stats();
});

/// Filters of the recruiter "Candidates" tab.
typedef ApplicantFilter = ({ApplicationStatus? status, String? jobId});

/// Recruiter: applicants of all jobs (filtered).
final recruiterApplicationsProvider = FutureProvider.autoDispose
    .family<List<Application>, ApplicantFilter>((ref, filter) {
  return ref
      .read(recruiterRepositoryProvider)
      .applications(status: filter.status, jobId: filter.jobId);
});

/// Recruiter: applicants of one job.
final jobApplicantsProvider =
    FutureProvider.autoDispose.family<List<Application>, String>((ref, jobId) {
  return ref.read(applicationRepositoryProvider).forJob(jobId);
});

/// One application + allowed next statuses (timeline / recruiter actions).
final applicationDetailProvider = FutureProvider.autoDispose
    .family<ApplicationDetail, String>((ref, applicationId) {
  return ref.read(applicationRepositoryProvider).getById(applicationId);
});
