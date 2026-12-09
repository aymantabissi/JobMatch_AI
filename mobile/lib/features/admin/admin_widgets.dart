import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/job_widgets.dart';

// Navigation + widgets shared by the admin pages.

const adminDestinations = [
  ShellDestination(Icons.insights_outlined, Icons.insights, 'Dashboard'),
  ShellDestination(Icons.group_outlined, Icons.group, 'Users'),
  ShellDestination(Icons.work_outline, Icons.work, 'Jobs'),
];

class AdminTab {
  static const dashboard = 0;
  static const users = 1;
  static const jobs = 2;
}

void onAdminNavigate(BuildContext context, int index) {
  switch (index) {
    case AdminTab.dashboard:
      context.go('/admin');
    case AdminTab.users:
      context.go('/admin/users');
    case AdminTab.jobs:
      context.go('/admin/jobs');
  }
}

/// Page title + subtitle.
class AdminHeader extends StatelessWidget {
  final String title;
  final String subtitle;

  const AdminHeader({super.key, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 4),
        Text(subtitle, style: const TextStyle(color: AppColors.muted)),
      ],
    );
  }
}

/// CANDIDATE / RECRUITER / ADMIN
class RoleTag extends StatelessWidget {
  final String role;
  const RoleTag(this.role, {super.key});

  @override
  Widget build(BuildContext context) {
    return switch (role) {
      'admin' => const JobTag(
        'Admin',
        icon: Icons.shield_outlined,
        background: AppColors.navy,
        foreground: Colors.white,
      ),
      'recruiter' => const JobTag(
        'Recruiter',
        icon: Icons.business_center_outlined,
        background: AppColors.primarySoft,
        foreground: AppColors.primary,
      ),
      _ => const JobTag('Candidate', icon: Icons.person_outline),
    };
  }
}

/// Small search field used above the lists.
class AdminSearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onSubmitted;

  const AdminSearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      textInputAction: TextInputAction.search,
      onSubmitted: onSubmitted,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(Icons.search),
        isDense: true,
        suffixIcon: IconButton(
          tooltip: 'Search',
          icon: const Icon(Icons.arrow_forward),
          onPressed: () => onSubmitted(controller.text),
        ),
      ),
    );
  }
}

/// Filter chips in one row (scrolls on small screens).
class AdminFilterChips<T> extends StatelessWidget {
  final List<(T?, String)> options; // (value, label), null = all
  final T? selected;
  final ValueChanged<T?> onSelected;

  const AdminFilterChips({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (value, label) in options)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(label),
                selected: value == selected,
                onSelected: (_) => onSelected(value),
              ),
            ),
        ],
      ),
    );
  }
}

/// "‹  Page 2 of 5  ›" + total.
class AdminPager extends StatelessWidget {
  final int page;
  final int pages;
  final int total;
  final String noun; // "users", "jobs"
  final ValueChanged<int> onPage;

  const AdminPager({
    super.key,
    required this.page,
    required this.pages,
    required this.total,
    required this.noun,
    required this.onPage,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            '$total $noun',
            style: const TextStyle(color: AppColors.muted),
          ),
        ),
        IconButton(
          tooltip: 'Previous page',
          onPressed: page > 1 ? () => onPage(page - 1) : null,
          icon: const Icon(Icons.chevron_left),
        ),
        Text('Page $page of $pages'),
        IconButton(
          tooltip: 'Next page',
          onPressed: page < pages ? () => onPage(page + 1) : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }
}

/// Yes / no dialog. [danger] paints the confirm button red.
Future<bool> confirmAdminAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool danger = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: danger
              ? TextButton.styleFrom(foregroundColor: AppColors.danger)
              : null,
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Sign-ups per day: one bar per day, single series (no legend), value in
/// a tooltip on hover / long press, only the busiest day labelled.
class SignupChart extends StatelessWidget {
  final List<({DateTime day, int count})> days;

  const SignupChart({super.key, required this.days});

  static const _height = 140.0;

  @override
  Widget build(BuildContext context) {
    final max = days.fold<int>(0, (m, d) => d.count > m ? d.count : m);
    final total = days.fold<int>(0, (s, d) => s + d.count);
    final busiest = max == 0 ? -1 : days.indexWhere((d) => d.count == max);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'New accounts',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 2),
            Text(
              '$total in the last ${days.length} days',
              style: const TextStyle(color: AppColors.muted, fontSize: 13),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: _height + 18, // bars + value label room
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < days.length; i++)
                    Expanded(
                      child: Tooltip(
                        message:
                            '${formatDate(days[i].day)}: ${days[i].count} sign-up${days[i].count == 1 ? '' : 's'}',
                        child: Padding(
                          // 2px gap between bars
                          padding: const EdgeInsets.symmetric(horizontal: 1),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              if (i == busiest)
                                Text(
                                  '${days[i].count}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ink,
                                  ),
                                ),
                              const SizedBox(height: 2),
                              Container(
                                // Zero days keep a 2px stub so the day exists
                                height: max == 0
                                    ? 2
                                    : (days[i].count / max * _height).clamp(
                                        2,
                                        _height,
                                      ),
                                decoration: BoxDecoration(
                                  color: days[i].count == 0
                                      ? AppColors.divider
                                      : AppColors.primary,
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(4),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // Baseline + first / last day (recessive axis)
            const Divider(height: 1, color: AppColors.border),
            const SizedBox(height: 6),
            if (days.isNotEmpty)
              Row(
                children: [
                  Text(
                    formatDate(days.first.day),
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.subtle,
                    ),
                  ),
                  const Spacer(),
                  const Text(
                    'Today',
                    style: TextStyle(fontSize: 11, color: AppColors.subtle),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
