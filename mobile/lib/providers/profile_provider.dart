import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/profile_repository.dart';
import '../models/candidate_profile.dart';

/// Candidate: my profile (used by the profile page and the apply form).
final myProfileProvider = FutureProvider.autoDispose<CandidateProfile>((ref) {
  return ref.read(profileRepositoryProvider).getMine();
});
