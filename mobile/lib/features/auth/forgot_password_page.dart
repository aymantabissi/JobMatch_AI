import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dio_client.dart';
import '../../core/theme.dart';
import '../../core/toast.dart';
import '../../core/validators.dart';
import '../../data/auth_repository.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/auth_layout.dart';

/// "Forgot password" in 2 steps:
/// 1. email -> the server sends a 6-digit code
/// 2. code + new password -> logged in (GoRouter then opens the home page)
class ForgotPasswordPage extends ConsumerStatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  ConsumerState<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends ConsumerState<ForgotPasswordPage> {
  final _emailForm = GlobalKey<FormState>();
  final _resetForm = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();

  bool _codeSent = false;
  bool _loading = false;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    // On step 2 ("Send a new code") the email form is not on screen
    final form = _emailForm.currentState;
    if (form != null && !form.validate()) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _loading = true);

    try {
      final message = await ref
          .read(authRepositoryProvider)
          .forgotPassword(_email.text.trim());
      if (!mounted) return;
      setState(() => _codeSent = true);
      showToast(messenger, message, type: ToastType.info);
    } catch (e) {
      showToast(messenger, apiError(e), type: ToastType.error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _reset() async {
    if (!_resetForm.currentState!.validate()) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _loading = true);

    try {
      final result = await ref.read(authRepositoryProvider).resetPassword(
            email: _email.text.trim(),
            code: _code.text.trim(),
            password: _password.text,
          );
      final notifier = ref.read(authProvider.notifier);
      if (result.needsTwoFactor) {
        // A new password must not skip 2FA: the router opens /login/2fa.
        showToast(messenger, 'Password changed. Enter your 2FA code.',
            type: ToastType.success);
        notifier.needsTwoFactor(result.twoFactorToken!);
      } else {
        showToast(messenger, 'Password changed. Welcome back!',
            type: ToastType.success);
        // Logged in: the router redirects to the home page of the role
        notifier.signedIn(result.user!);
      }
    } catch (e) {
      showToast(messenger, apiError(e), type: ToastType.error);
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: _codeSent ? 'Check your email' : 'Forgot your password?',
      subtitle: _codeSent
          ? 'Enter the 6-digit code we sent to ${_email.text.trim()}.'
          : "Enter your email and we'll send you a code to reset it.",
      child: _codeSent ? _resetStep() : _emailStep(),
    );
  }

  Widget _emailStep() {
    return Form(
      key: _emailForm,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            label: 'Email address',
            hint: 'you@example.com',
            icon: Icons.mail_outline,
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.email],
            onSubmitted: (_) => _sendCode(),
            validator: validateEmail,
          ),
          const SizedBox(height: 24),
          LoadingButton(label: 'Send code', loading: _loading, onPressed: _sendCode),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => context.go('/login'),
            child: const Text('Back to sign in'),
          ),
        ],
      ),
    );
  }

  Widget _resetStep() {
    return Form(
      key: _resetForm,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            label: 'Code',
            hint: '6 digits',
            icon: Icons.pin_outlined,
            controller: _code,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.oneTimeCode],
            validator: (v) => RegExp(r'^\d{6}$').hasMatch((v ?? '').trim())
                ? null
                : 'Le code contient 6 chiffres',
          ),
          const SizedBox(height: 18),
          AppTextField(
            label: 'New password',
            hint: '8+ characters, letters and numbers',
            icon: Icons.lock_outline,
            controller: _password,
            password: true,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.newPassword],
            onSubmitted: (_) => _reset(),
            validator: validatePassword,
          ),
          const SizedBox(height: 24),
          LoadingButton(
            label: 'Reset password',
            loading: _loading,
            onPressed: _reset,
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              TextButton(
                onPressed: _loading ? null : _sendCode,
                child: const Text('Send a new code'),
              ),
              TextButton(
                onPressed: () => setState(() => _codeSent = false),
                child: const Text('Change email'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'The code is valid for 15 minutes.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.subtle, fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}
