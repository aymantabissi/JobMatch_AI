import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/dio_client.dart';
import '../../core/theme.dart';
import '../../core/toast.dart';
import '../../data/auth_repository.dart';
import '../../models/app_user.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_text_field.dart';

/// Two-factor authentication (Google Authenticator, Authy, …):
/// turn on with a QR code, turn off, get new recovery codes.
class TwoFactorPanel extends ConsumerStatefulWidget {
  final bool enabled;

  const TwoFactorPanel({super.key, required this.enabled});

  @override
  ConsumerState<TwoFactorPanel> createState() => _TwoFactorPanelState();
}

class _TwoFactorPanelState extends ConsumerState<TwoFactorPanel> {
  bool _busy = false;

  AuthRepository get _repo => ref.read(authRepositoryProvider);

  // 1) server makes a secret  2) user scans the QR  3) user types a code
  Future<void> _enable() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    TwoFactorSetup setup;
    try {
      setup = await _repo.setupTwoFactor();
    } catch (e) {
      showToast(messenger, apiError(e), type: ToastType.error);
      if (mounted) setState(() => _busy = false);
      return;
    }
    if (!mounted) return;
    setState(() => _busy = false);

    final result = await showDialog<(AppUser, List<String>)>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _CodeDialog<(AppUser, List<String>)>(
        title: 'Turn on two-factor authentication',
        header: _QrSetup(setup: setup),
        confirmLabel: 'Turn on',
        action: (_, code) => _repo.enableTwoFactor(code),
      ),
    );
    if (result == null || !mounted) return;

    final (user, codes) = result;
    ref.read(authProvider.notifier).updateUser(user);
    showToast(messenger, 'Two-factor authentication is on',
        type: ToastType.success);
    await _showRecoveryCodes(codes);
  }

  Future<void> _disable() async {
    final messenger = ScaffoldMessenger.of(context);
    final user = await showDialog<AppUser>(
      context: context,
      builder: (_) => _CodeDialog<AppUser>(
        title: 'Turn off two-factor authentication?',
        header: const Text(
          'Your account will only be protected by your password.',
        ),
        askPassword: true,
        allowRecoveryCode: true,
        confirmLabel: 'Turn off',
        danger: true,
        action: (password, code) =>
            _repo.disableTwoFactor(password: password, code: code),
      ),
    );
    if (user == null || !mounted) return;
    ref.read(authProvider.notifier).updateUser(user);
    showToast(messenger, 'Two-factor authentication is off',
        type: ToastType.info);
  }

  Future<void> _newRecoveryCodes() async {
    final codes = await showDialog<List<String>>(
      context: context,
      builder: (_) => _CodeDialog<List<String>>(
        title: 'New recovery codes',
        header: const Text(
          'Your old recovery codes will stop working.',
        ),
        confirmLabel: 'Generate',
        action: (_, code) => _repo.regenerateRecoveryCodes(code),
      ),
    );
    if (codes == null || !mounted) return;
    await _showRecoveryCodes(codes);
  }

  Future<void> _showRecoveryCodes(List<String> codes) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _RecoveryCodesDialog(codes: codes),
    );
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.enabled;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              on ? Icons.verified_user : Icons.shield_outlined,
              color: on ? AppColors.success : AppColors.subtle,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                on
                    ? 'On — sign-in asks for a code from your authenticator app.'
                    : 'Off — add a code from Google Authenticator (or Authy) '
                        'when you sign in.',
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: on
              ? [
                  OutlinedButton.icon(
                    onPressed: _newRecoveryCodes,
                    icon: const Icon(Icons.key_outlined, size: 20),
                    label: const Text('New recovery codes'),
                  ),
                  TextButton(
                    onPressed: _disable,
                    style: TextButton.styleFrom(
                        foregroundColor: AppColors.danger),
                    child: const Text('Turn off'),
                  ),
                ]
              : [
                  SizedBox(
                    width: 220,
                    child: LoadingButton(
                      label: 'Turn on 2FA',
                      loading: _busy,
                      onPressed: _enable,
                    ),
                  ),
                ],
        ),
      ],
    );
  }
}

/// QR code + the secret written out (for phones that can't scan).
class _QrSetup extends StatelessWidget {
  final TwoFactorSetup setup;

  const _QrSetup({required this.setup});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          '1. Open Google Authenticator (or Authy) and scan this QR code.',
        ),
        const SizedBox(height: 12),
        Center(
          child: Container(
            padding: const EdgeInsets.all(8),
            color: Colors.white,
            child: QrImageView(
              data: setup.otpauthUrl,
              size: 180,
              backgroundColor: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text("Can't scan? Enter this key:",
            style: TextStyle(color: AppColors.muted, fontSize: 13)),
        const SizedBox(height: 4),
        SelectableText(
          setup.secret,
          style: const TextStyle(
            fontFamily: 'monospace',
            fontWeight: FontWeight.w700,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 16),
        const Text('2. Type the 6-digit code shown in the app.'),
      ],
    );
  }
}

/// Dialog asking for a 2FA code (and the password if needed).
/// Runs [action] itself so errors (wrong code…) show inside the dialog;
/// pops with the result when it works.
class _CodeDialog<T> extends StatefulWidget {
  final String title;
  final Widget header;
  final String confirmLabel;
  final bool askPassword;
  final bool allowRecoveryCode;
  final bool danger;
  final Future<T> Function(String password, String code) action;

  const _CodeDialog({
    super.key,
    required this.title,
    required this.header,
    required this.confirmLabel,
    required this.action,
    this.askPassword = false,
    this.allowRecoveryCode = false,
    this.danger = false,
  });

  @override
  State<_CodeDialog<T>> createState() => _CodeDialogState<T>();
}

class _CodeDialogState<T> extends State<_CodeDialog<T>> {
  final _password = TextEditingController();
  final _code = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final code = _code.text.trim();
    if (code.isEmpty || (widget.askPassword && _password.text.isEmpty)) {
      setState(() => _error = 'Please fill in every field');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await widget.action(_password.text, code);
      if (mounted) Navigator.of(context).pop(result);
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = apiError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              widget.header,
              const SizedBox(height: 16),
              if (widget.askPassword) ...[
                TextField(
                  key: const Key('2fa-password'),
                  controller: _password,
                  obscureText: true,
                  decoration:
                      const InputDecoration(labelText: 'Your password'),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                key: const Key('2fa-code'),
                controller: _code,
                autofocus: !widget.askPassword,
                keyboardType: widget.allowRecoveryCode
                    ? TextInputType.text
                    : TextInputType.number,
                decoration: InputDecoration(
                  labelText: widget.allowRecoveryCode
                      ? 'Authenticator code or recovery code'
                      : '6-digit code',
                ),
                onSubmitted: (_) => _submit(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: const TextStyle(color: AppColors.danger)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _loading ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _loading ? null : _submit,
          style: widget.danger
              ? TextButton.styleFrom(foregroundColor: AppColors.danger)
              : null,
          child: _loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

/// Shown once: the server only keeps hashes of these codes.
class _RecoveryCodesDialog extends StatelessWidget {
  final List<String> codes;

  const _RecoveryCodesDialog({required this.codes});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Save your recovery codes'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'If you lose your phone, each code lets you sign in once. '
              'Keep them somewhere safe — they will not be shown again.',
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Wrap(
                spacing: 24,
                runSpacing: 8,
                children: [
                  for (final c in codes)
                    Text(
                      c,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton.icon(
          onPressed: () async {
            final messenger = ScaffoldMessenger.of(context);
            await Clipboard.setData(ClipboardData(text: codes.join('\n')));
            showToast(messenger, 'Codes copied', type: ToastType.info);
          },
          icon: const Icon(Icons.copy, size: 18),
          label: const Text('Copy'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('I saved them'),
        ),
      ],
    );
  }
}
