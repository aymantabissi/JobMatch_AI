import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dio_client.dart';
import '../../core/theme.dart';
import '../../core/toast.dart';
import '../../data/auth_repository.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/auth_layout.dart';

/// Shown after sign-up until the 6-digit code sent by email is entered.
/// (The router keeps unverified users on this page.)
class VerifyEmailPage extends ConsumerStatefulWidget {
  const VerifyEmailPage({super.key});

  @override
  ConsumerState<VerifyEmailPage> createState() => _VerifyEmailPageState();
}

class _VerifyEmailPageState extends ConsumerState<VerifyEmailPage> {
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();
  bool _loading = false;
  bool _resending = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (!_form.currentState!.validate()) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _loading = true);
    try {
      final user =
          await ref.read(authRepositoryProvider).verifyEmail(_code.text.trim());
      showToast(messenger, 'Email verified. Welcome!', type: ToastType.success);
      // emailVerified = true -> the router opens the home page
      ref.read(authProvider.notifier).updateUser(user);
    } catch (e) {
      showToast(messenger, apiError(e), type: ToastType.error);
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resend() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _resending = true);
    try {
      await ref.read(authRepositoryProvider).resendVerification();
      showToast(messenger, 'A new code was sent', type: ToastType.info);
    } catch (e) {
      showToast(messenger, apiError(e), type: ToastType.error);
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = ref.watch(authProvider.select((s) => s.user?.email)) ?? '';

    return AuthLayout(
      title: 'Verify your email',
      subtitle: 'We sent a 6-digit code to $email.',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTextField(
              label: 'Verification code',
              hint: '6 digits',
              icon: Icons.mark_email_read_outlined,
              controller: _code,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.oneTimeCode],
              onSubmitted: (_) => _verify(),
              validator: (v) => RegExp(r'^\d{6}$').hasMatch((v ?? '').trim())
                  ? null
                  : 'Le code contient 6 chiffres',
            ),
            const SizedBox(height: 24),
            LoadingButton(label: 'Verify', loading: _loading, onPressed: _verify),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                TextButton(
                  onPressed: _resending ? null : _resend,
                  child: Text(_resending ? 'Sending…' : 'Send a new code'),
                ),
                TextButton(
                  onPressed: () => ref.read(authProvider.notifier).logout(),
                  child: const Text('Sign out'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              "Can't find it? Check your spam folder. The code is valid "
              'for 15 minutes.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.subtle, fontSize: 12.5),
            ),
          ],
        ),
      ),
    );
  }
}
