import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../core/toast.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/auth_layout.dart';

/// Second login step when 2FA is on: code from the authenticator app,
/// or one of the recovery codes.
class TwoFactorLoginPage extends ConsumerStatefulWidget {
  const TwoFactorLoginPage({super.key});

  @override
  ConsumerState<TwoFactorLoginPage> createState() => _TwoFactorLoginPageState();
}

class _TwoFactorLoginPageState extends ConsumerState<TwoFactorLoginPage> {
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();
  bool _useRecovery = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final messenger = ScaffoldMessenger.of(context);
    final ok = await ref
        .read(authProvider.notifier)
        .completeTwoFactor(_code.text.trim());
    if (ok) {
      showToast(messenger, 'Welcome back!', type: ToastType.success);
    } else {
      final error = ref.read(authProvider).error ?? 'Code incorrect';
      showToast(messenger, error, type: ToastType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loading = ref.watch(authProvider.select((s) => s.loading));

    return AuthLayout(
      title: 'Two-step verification',
      subtitle: _useRecovery
          ? 'Enter one of your recovery codes (each works once).'
          : 'Enter the 6-digit code from your authenticator app.',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTextField(
              key: ValueKey(_useRecovery),
              label: _useRecovery ? 'Recovery code' : 'Authentication code',
              hint: _useRecovery ? 'XXXX-XXXX' : '6 digits',
              icon: _useRecovery ? Icons.key_outlined : Icons.phonelink_lock,
              controller: _code,
              keyboardType:
                  _useRecovery ? TextInputType.text : TextInputType.number,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.oneTimeCode],
              onSubmitted: (_) => _submit(),
              validator: (v) {
                final value = (v ?? '').trim();
                if (_useRecovery) {
                  return value.replaceAll(RegExp(r'[^0-9A-Fa-f]'), '').length == 8
                      ? null
                      : 'Format: XXXX-XXXX';
                }
                return RegExp(r'^\d{6}$').hasMatch(value)
                    ? null
                    : 'Le code contient 6 chiffres';
              },
            ),
            const SizedBox(height: 24),
            LoadingButton(label: 'Verify', loading: loading, onPressed: _submit),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                TextButton(
                  onPressed: () => setState(() {
                    _useRecovery = !_useRecovery;
                    _code.clear();
                  }),
                  child: Text(
                    _useRecovery
                        ? 'Use the authenticator app'
                        : 'Use a recovery code',
                  ),
                ),
                TextButton(
                  onPressed: () =>
                      ref.read(authProvider.notifier).cancelTwoFactor(),
                  child: const Text('Back to sign in'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Codes change every 30 seconds. Check that your phone time is '
              'correct.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.subtle, fontSize: 12.5),
            ),
          ],
        ),
      ),
    );
  }
}
