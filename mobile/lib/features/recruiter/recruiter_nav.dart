import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../widgets/app_shell.dart';

/// Tabs shared by the recruiter pages (bottom bar on mobile, header on web).
const recruiterDestinations = [
  ShellDestination(Icons.dashboard_outlined, Icons.dashboard, 'Dashboard'),
  ShellDestination(Icons.work_outline, Icons.work, 'Jobs'),
  ShellDestination(Icons.people_outline, Icons.people, 'Candidates'),
];

class RecruiterTab {
  static const dashboard = 0;
  static const jobs = 1;
  static const candidates = 2;
}

void onRecruiterNavigate(BuildContext context, int index) {
  switch (index) {
    case RecruiterTab.dashboard:
      context.go('/recruiter');
    case RecruiterTab.jobs:
      context.go('/recruiter/jobs');
    case RecruiterTab.candidates:
      context.go('/recruiter/candidates');
  }
}

/// "Post a job" button shown in the header (tablet/desktop).
class PostJobButton extends StatelessWidget {
  const PostJobButton({super.key});

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: () => context.go('/recruiter/jobs/new'),
      icon: const Icon(Icons.add, size: 20),
      label: const Text('Post a job'),
    );
  }
}
