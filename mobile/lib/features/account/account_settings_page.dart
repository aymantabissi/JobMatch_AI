import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dio_client.dart';
import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../core/toast.dart';
import '../../core/validators.dart';
import '../../data/auth_repository.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_text_field.dart';
import 'push_panel.dart';
import 'two_factor_panel.dart';

/// Account settings (candidates and recruiters):
/// name / company, password, 2FA, delete account.
class AccountSettingsPage extends ConsumerWidget {
  const AccountSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider.select((s) => s.user));

    return Scaffold(
      appBar: AppBar(title: const Text('Account settings')),
      body: user == null
          ? const SizedBox.shrink()
          : SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: MaxWidthBox(
                maxWidth: 640,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _InfoSection(
                      fullName: user.fullName,
                      email: user.email,
                      companyName:
                          user.role == 'recruiter' ? user.companyName ?? '' : null,
                    ),
                    const SizedBox(height: 16),
                    const _PasswordSection(),
                    const SizedBox(height: 16),
                    const _Section(
                      title: 'Browser notifications',
                      subtitle:
                          'Get alerts on this device, even when JobMatch is closed.',
                      child: PushPanel(),
                    ),
                    const SizedBox(height: 16),
                    _Section(
                      title: 'Two-factor authentication',
                      subtitle: 'A code from your phone on every sign-in.',
                      child: TwoFactorPanel(enabled: user.twoFactorEnabled),
                    ),
                    const SizedBox(height: 16),
                    _DangerSection(twoFactorEnabled: user.twoFactorEnabled),
                  ],
                ),
              ),
            ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;
  final Color? borderColor;

  const _Section({
    required this.title,
    required this.child,
    this.subtitle,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: borderColor == null
          ? null
          : RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: borderColor!),
            ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              Text(subtitle!,
                  style: const TextStyle(color: AppColors.muted, fontSize: 13)),
            ],
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Name / company
// ---------------------------------------------------------------------------

class _InfoSection extends ConsumerStatefulWidget {
  final String fullName;
  final String email;
  final String? companyName; // null for candidates

  const _InfoSection({
    required this.fullName,
    required this.email,
    this.companyName,
  });

  @override
  ConsumerState<_InfoSection> createState() => _InfoSectionState();
}

class _InfoSectionState extends ConsumerState<_InfoSection> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.fullName);
  late final _company = TextEditingController(text: widget.companyName ?? '');
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _company.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      final user = await ref.read(authRepositoryProvider).updateAccount(
            fullName: _name.text.trim(),
            companyName:
                widget.companyName == null ? null : _company.text.trim(),
          );
      ref.read(authProvider.notifier).updateUser(user);
      showToast(messenger, 'Account updated', type: ToastType.success);
    } catch (e) {
      showToast(messenger, apiError(e), type: ToastType.error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _Section(
      title: 'Your information',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTextField(
              label: 'Full name',
              icon: Icons.person_outline,
              controller: _name,
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'Nom obligatoire' : null,
            ),
            if (widget.companyName != null) ...[
              const SizedBox(height: 16),
              AppTextField(
                label: 'Company name',
                icon: Icons.apartment_outlined,
                controller: _company,
                validator: (v) => (v ?? '').trim().isEmpty
                    ? 'Company name obligatoire'
                    : null,
              ),
            ],
            const SizedBox(height: 16),
            const Text('Email',
                style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.mail_outline,
                      size: 20, color: AppColors.subtle),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(widget.email,
                        style: const TextStyle(color: AppColors.muted)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Align(
              alignment: Alignment.centerRight,
              child: SizedBox(
                width: 180,
                child: LoadingButton(
                  label: 'Save',
                  loading: _saving,
                  onPressed: _save,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Password
// ---------------------------------------------------------------------------

class _PasswordSection extends ConsumerStatefulWidget {
  const _PasswordSection();

  @override
  ConsumerState<_PasswordSection> createState() => _PasswordSectionState();
}

class _PasswordSectionState extends ConsumerState<_PasswordSection> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _new.addListener(() => setState(() {})); // live strength bar
  }

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      final user = await ref.read(authRepositoryProvider).changePassword(
            currentPassword: _current.text,
            newPassword: _new.text,
          );
      ref.read(authProvider.notifier).updateUser(user);
      _current.clear();
      _new.clear();
      _confirm.clear();
      showToast(
        messenger,
        'Password changed. Other devices were signed out.',
        type: ToastType.success,
      );
    } catch (e) {
      showToast(messenger, apiError(e), type: ToastType.error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strength = passwordStrength(_new.text);
    final (label, color) = switch (strength) {
      1 => ('Weak', AppColors.danger),
      2 => ('Good', AppColors.warning),
      3 => ('Strong', AppColors.success),
      _ => ('', AppColors.divider),
    };

    return _Section(
      title: 'Password',
      subtitle: 'Changing it signs you out on your other devices.',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTextField(
              label: 'Current password',
              icon: Icons.lock_outline,
              controller: _current,
              password: true,
              autofillHints: const [AutofillHints.password],
              validator: (v) =>
                  (v ?? '').isEmpty ? 'Mot de passe actuel obligatoire' : null,
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'New password',
              hint: '8+ characters, letters and numbers',
              icon: Icons.lock_reset,
              controller: _new,
              password: true,
              autofillHints: const [AutofillHints.newPassword],
              validator: validatePassword,
            ),
            if (_new.text.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  for (var i = 1; i <= 3; i++) ...[
                    Expanded(
                      child: Container(
                        height: 5,
                        decoration: BoxDecoration(
                          color: i <= strength ? color : AppColors.divider,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                    if (i < 3) const SizedBox(width: 4),
                  ],
                  const SizedBox(width: 10),
                  Text(label,
                      style: TextStyle(color: color, fontWeight: FontWeight.w700)),
                ],
              ),
            ],
            const SizedBox(height: 16),
            AppTextField(
              label: 'Confirm new password',
              icon: Icons.lock_reset,
              controller: _confirm,
              password: true,
              validator: (v) =>
                  v != _new.text ? 'Les mots de passe ne correspondent pas' : null,
            ),
            const SizedBox(height: 20),
            Align(
              alignment: Alignment.centerRight,
              child: SizedBox(
                width: 220,
                child: LoadingButton(
                  label: 'Change password',
                  loading: _saving,
                  onPressed: _save,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Delete account
// ---------------------------------------------------------------------------

class _DangerSection extends ConsumerWidget {
  final bool twoFactorEnabled;

  const _DangerSection({required this.twoFactorEnabled});

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);

    // The dialog returns (password, 2FA code), or null if cancelled
    final typed = await showDialog<(String, String?)>(
      context: context,
      builder: (_) => _DeleteDialog(askCode: twoFactorEnabled),
    );
    if (typed == null) return;
    final (password, code) = typed;

    try {
      await ref
          .read(authRepositoryProvider)
          .deleteAccount(password, code: code);
      showToast(messenger, 'Your account was deleted', type: ToastType.info);
      // Logged out -> back to the public landing page
      ref.read(authProvider.notifier).signedOut();
      router.go('/onboarding');
    } catch (e) {
      showToast(messenger, apiError(e), type: ToastType.error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _Section(
      title: 'Delete account',
      subtitle: 'Permanently delete your account and all its data.',
      borderColor: const Color(0xFFF3C2C2),
      child: Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          onPressed: () => _delete(context, ref),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.danger,
            side: const BorderSide(color: AppColors.danger),
          ),
          icon: const Icon(Icons.delete_outline, size: 20),
          label: const Text('Delete my account'),
        ),
      ),
    );
  }
}

/// Confirmation dialog: owns its text field (disposed with the dialog).
class _DeleteDialog extends StatefulWidget {
  final bool askCode; // 2FA on: a code is needed too

  const _DeleteDialog({required this.askCode});

  @override
  State<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends State<_DeleteDialog> {
  final _password = TextEditingController();
  final _code = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Delete your account?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'This deletes your account and its data (profile, CV, '
              'applications, job posts…). It cannot be undone.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _password,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Your password'),
            ),
            if (widget.askCode) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _code,
                decoration: const InputDecoration(
                  labelText: 'Authenticator code or recovery code',
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop((
            _password.text,
            widget.askCode ? _code.text.trim() : null,
          )),
          style: TextButton.styleFrom(foregroundColor: AppColors.danger),
          child: const Text('Delete forever'),
        ),
      ],
    );
  }
}
