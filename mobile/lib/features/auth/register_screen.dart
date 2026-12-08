import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../core/toast.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/auth_layout.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  final _fullName = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _company = TextEditingController();

  String _role = 'candidate';

  @override
  void dispose() {
    _fullName.dispose();
    _email.dispose();
    _password.dispose();
    _company.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();

    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);

    final success = await container.read(authProvider.notifier).register(
          fullName: _fullName.text.trim(),
          email: _email.text.trim(),
          password: _password.text,
          role: _role,
          companyName: _role == 'recruiter' ? _company.text.trim() : null,
        );

    final auth = container.read(authProvider);

    if (success) {
      showToast(
        messenger,
        'Account created successfully!',
        type: ToastType.success,
      );
    } else {
      showToast(
        messenger,
        auth.error ?? 'Registration failed',
        type: ToastType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final loading = ref.watch(authProvider.select((s) => s.loading));

    return AuthLayout(
      title: 'Create your account',
      subtitle: 'Join JobMatch AI in less than a minute.',
      child: Form(
        key: _formKey,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'I am a…',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _RoleCard(
                      icon: Icons.person_search_outlined,
                      title: 'Candidate',
                      subtitle: 'Looking for a job',
                      selected: _role == 'candidate',
                      onTap: () => setState(() => _role = 'candidate'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _RoleCard(
                      icon: Icons.business_center_outlined,
                      title: 'Recruiter',
                      subtitle: 'Hiring talent',
                      selected: _role == 'recruiter',
                      onTap: () => setState(() => _role = 'recruiter'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              AppTextField(
                label: 'Full name',
                hint: 'e.g. Sara El Amrani',
                icon: Icons.person_outline,
                controller: _fullName,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.name],
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Nom obligatoire';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 18),
              AppTextField(
                label: 'Email address',
                hint: 'you@example.com',
                icon: Icons.mail_outline,
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                validator: (value) {
                  if (value == null || !value.trim().contains('@')) {
                    return 'Email invalide';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 18),
              AppTextField(
                label: 'Password',
                hint: 'At least 6 characters',
                icon: Icons.lock_outline,
                controller: _password,
                password: true,
                textInputAction: _role == 'recruiter'
                    ? TextInputAction.next
                    : TextInputAction.done,
                autofillHints: const [AutofillHints.newPassword],
                validator: (value) {
                  if (value == null || value.length < 6) {
                    return 'Minimum 6 caractères';
                  }
                  return null;
                },
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                alignment: Alignment.topCenter,
                child: _role == 'recruiter'
                    ? Padding(
                        padding: const EdgeInsets.only(top: 18),
                        child: AppTextField(
                          label: 'Company name',
                          hint: 'Your company',
                          icon: Icons.apartment_outlined,
                          controller: _company,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.organizationName],
                          validator: (value) {
                            if (_role == 'recruiter' &&
                                (value == null || value.trim().isEmpty)) {
                              return 'Company name obligatoire';
                            }
                            return null;
                          },
                        ),
                      )
                    : const SizedBox(width: double.infinity),
              ),
              const SizedBox(height: 28),
              LoadingButton(
                label: 'Create account',
                loading: loading,
                onPressed: _submit,
              ),
              const SizedBox(height: 12),
              const Text(
                'By creating an account, you agree to our Terms '
                'and Privacy Policy.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppColors.subtle),
              ),
              const SizedBox(height: 8),
              AuthSwitchLink(
                question: 'Already have an account?',
                action: 'Sign in',
                onTap: () {
                  ref.read(authProvider.notifier).clearError();
                  context.go('/login');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _RoleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppColors.primarySoft : AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected ? AppColors.primary : AppColors.border,
                width: selected ? 2 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      icon,
                      color: selected ? AppColors.primary : AppColors.muted,
                    ),
                    const Spacer(),
                    Icon(
                      selected
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      size: 18,
                      color: selected ? AppColors.primary : AppColors.border,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
