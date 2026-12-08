import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../widgets/app_shell.dart';

/// Tabs shared by all candidate pages (bottom bar on mobile, header on web).
const candidateDestinations = [
  ShellDestination(Icons.search, Icons.search, 'Find jobs'),
  ShellDestination(Icons.bookmark_border, Icons.bookmark, 'Saved jobs'),
  ShellDestination(
    Icons.description_outlined,
    Icons.description,
    'Applications',
  ),
  ShellDestination(Icons.person_outline, Icons.person, 'Profile'),
];

class CandidateTab {
  static const findJobs = 0;
  static const saved = 1;
  static const applications = 2;
  static const profile = 3;
}

void onCandidateNavigate(BuildContext context, int index) {
  switch (index) {
    case CandidateTab.findJobs:
      context.go('/candidate');
    case CandidateTab.applications:
      context.go('/candidate/applications');
    case CandidateTab.saved:
      context.go('/candidate/saved');
    case CandidateTab.profile:
      context.go('/candidate/profile');
  }
}
