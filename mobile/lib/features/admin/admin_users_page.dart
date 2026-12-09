import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dio_client.dart';
import '../../core/format.dart';
import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../core/toast.dart';
import '../../data/admin_repository.dart';
import '../../models/admin.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/application_widgets.dart';
import '../../widgets/job_widgets.dart';
import 'admin_widgets.dart';

/// All accounts: search, filter, suspend / reactivate, delete.
class AdminUsersPage extends ConsumerStatefulWidget {
  final String initialQuery;

  const AdminUsersPage({super.key, this.initialQuery = ''});

  @override
  ConsumerState<AdminUsersPage> createState() => _AdminUsersPageState();
}

class _AdminUsersPageState extends ConsumerState<AdminUsersPage> {
  late final _search = TextEditingController(text: widget.initialQuery);
  late AdminUserQuery _query = (
    q: widget.initialQuery,
    role: null,
    status: null,
    page: 1,
  );

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _update({
    String? q,
    String? role,
    String? status,
    bool keepRole = true,
    bool keepStatus = true,
    int page = 1,
  }) {
    setState(() {
      _query = (
        q: q ?? _query.q,
        role: keepRole ? _query.role : role,
        status: keepStatus ? _query.status : status,
        page: page,
      );
    });
  }

  void _refresh() {
    ref.invalidate(adminUsersProvider);
    ref.invalidate(adminStatsProvider);
  }

  Future<void> _toggleSuspended(AdminUser user) async {
    final suspend = !user.suspended;
    final ok = await confirmAdminAction(
      context,
      title: suspend
          ? 'Suspend ${user.fullName}?'
          : 'Reactivate ${user.fullName}?',
      message: suspend
          ? 'They are signed out right away and can no longer sign in.'
                '${user.role == 'recruiter' ? ' Their open jobs are closed.' : ''}'
          : 'They can sign in again.',
      confirmLabel: suspend ? 'Suspend' : 'Reactivate',
      danger: suspend,
    );
    if (!ok || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      final (_, jobsClosed) = await ref
          .read(adminRepositoryProvider)
          .setSuspended(user.id, suspend);
      showToast(
        messenger,
        suspend
            ? 'Account suspended${jobsClosed > 0 ? ' · $jobsClosed job(s) closed' : ''}'
            : 'Account reactivated',
        type: suspend ? ToastType.info : ToastType.success,
      );
      _refresh();
    } catch (e) {
      showToast(messenger, apiError(e), type: ToastType.error);
    }
  }

  Future<void> _delete(AdminUser user) async {
    final ok = await confirmAdminAction(
      context,
      title: 'Delete ${user.fullName}?',
      message: user.role == 'recruiter'
          ? 'The account, its job posts and their applications are deleted. '
                'This cannot be undone.'
          : 'The account, its profile, CV and applications are deleted. '
                'This cannot be undone.',
      confirmLabel: 'Delete forever',
      danger: true,
    );
    if (!ok || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(adminRepositoryProvider).deleteUser(user.id);
      showToast(messenger, 'User deleted', type: ToastType.info);
      _refresh();
    } catch (e) {
      showToast(messenger, apiError(e), type: ToastType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(adminUsersProvider(_query));
    final page = async.value;

    final Widget list;
    if (async.hasError && page == null) {
      list = MessageBlock(
        icon: Icons.cloud_off_outlined,
        title: 'Could not load users',
        message: apiError(async.error!),
        actionLabel: 'Retry',
        onAction: _refresh,
      );
    } else if (page == null) {
      list = const LoadingBlock();
    } else if (page.items.isEmpty) {
      list = const MessageBlock(
        icon: Icons.person_search_outlined,
        title: 'No users found',
        message: 'Try another search or filter.',
      );
    } else {
      list = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Column(
              children: [
                for (var i = 0; i < page.items.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _UserRow(
                    user: page.items[i],
                    onToggleSuspended: () => _toggleSuspended(page.items[i]),
                    onDelete: () => _delete(page.items[i]),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          AdminPager(
            page: page.page,
            pages: page.pages,
            total: page.total,
            noun: page.total == 1 ? 'user' : 'users',
            onPage: (p) => _update(page: p),
          ),
        ],
      );
    }

    return AppShell(
      selectedIndex: AdminTab.users,
      destinations: adminDestinations,
      onNavigate: onAdminNavigate,
      body: RefreshIndicator(
        onRefresh: () async => _refresh(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: 28),
          child: MaxWidthBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AdminHeader(
                  title: 'Users',
                  subtitle: 'Candidates, recruiters and admins.',
                ),
                const SizedBox(height: 20),
                AdminSearchField(
                  controller: _search,
                  hint: 'Name, email or company',
                  onSubmitted: (q) => _update(q: q),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    AdminFilterChips<String>(
                      options: const [
                        (null, 'All roles'),
                        ('candidate', 'Candidates'),
                        ('recruiter', 'Recruiters'),
                        ('admin', 'Admins'),
                      ],
                      selected: _query.role,
                      onSelected: (r) => _update(role: r, keepRole: false),
                    ),
                    AdminFilterChips<String>(
                      options: const [
                        (null, 'Any status'),
                        ('active', 'Active'),
                        ('suspended', 'Suspended'),
                      ],
                      selected: _query.status,
                      onSelected: (s) => _update(status: s, keepStatus: false),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                list,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UserRow extends StatelessWidget {
  final AdminUser user;
  final VoidCallback onToggleSuspended;
  final VoidCallback onDelete;

  const _UserRow({
    required this.user,
    required this.onToggleSuspended,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final u = user;
    final activity = u.role == 'recruiter'
        ? '${u.jobsCount} job${u.jobsCount == 1 ? '' : 's'}'
        : u.role == 'candidate'
        ? '${u.applicationsCount} application${u.applicationsCount == 1 ? '' : 's'}'
        : null;
    final details = [
      if (u.companyName != null && u.companyName!.isNotEmpty) u.companyName!,
      ?activity,
      'joined ${formatDate(u.createdAt)}',
      u.lastLoginAt == null
          ? 'never signed in'
          : 'last sign-in ${timeAgo(u.lastLoginAt)}',
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: u.suspended
                ? AppColors.background
                : AppColors.primarySoft,
            child: Text(
              u.fullName.isEmpty ? '?' : u.fullName[0].toUpperCase(),
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: u.suspended ? AppColors.subtle : AppColors.primary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  u.fullName,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(u.email, style: const TextStyle(color: AppColors.muted)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    RoleTag(u.role),
                    if (u.suspended)
                      const JobTag(
                        'Suspended',
                        icon: Icons.block,
                        background: Color(0xFFFDECEC),
                        foreground: AppColors.danger,
                      ),
                    if (!u.emailVerified)
                      const JobTag(
                        'Email not verified',
                        icon: Icons.mark_email_unread_outlined,
                        background: AppColors.warningSoft,
                        foreground: AppColors.warning,
                      ),
                    if (u.twoFactorEnabled)
                      const JobTag(
                        '2FA',
                        icon: Icons.verified_user_outlined,
                        background: AppColors.successSoft,
                        foreground: AppColors.success,
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  details,
                  style: const TextStyle(color: AppColors.subtle, fontSize: 12),
                ),
              ],
            ),
          ),
          // Admins are not managed from here
          if (!u.isAdmin)
            PopupMenuButton<String>(
              tooltip: 'Actions for ${u.fullName}',
              onSelected: (v) =>
                  v == 'delete' ? onDelete() : onToggleSuspended(),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'suspend',
                  child: Row(
                    children: [
                      Icon(
                        u.suspended ? Icons.lock_open : Icons.block,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Text(u.suspended ? 'Reactivate' : 'Suspend'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(
                        Icons.delete_outline,
                        size: 20,
                        color: AppColors.danger,
                      ),
                      SizedBox(width: 10),
                      Text('Delete', style: TextStyle(color: AppColors.danger)),
                    ],
                  ),
                ),
              ],
            )
          else
            const SizedBox(width: 48),
        ],
      ),
    );
  }
}
