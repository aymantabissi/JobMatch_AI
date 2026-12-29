import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/toast.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/auth_layout.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();

  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();

    // Nchdo hadou 9bel await, 7it screen y9der yt-disposa mn ba3d redirect
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);

    final success = await container
        .read(authProvider.notifier)
        .login(_email.text.trim(), _password.text);

    final auth = container.read(authProvider);

    if (success && auth.user == null) {
      // 2FA on: the router opens the code page, no welcome yet.
      return;
    } else if (success) {
      final name = auth.user?.firstName ?? '';
      showToast(
        messenger,
        name.isEmpty ? 'Welcome back!' : 'Welcome back, $name!',
        type: ToastType.success,
      );
    } else {
      showToast(
        messenger,
        auth.error ?? 'Login failed',
        type: ToastType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final loading = ref.watch(authProvider.select((s) => s.loading));

    return AuthLayout(
      title: 'Welcome back',
      subtitle: 'Sign in to continue your job search.',
      child: Form(
        key: _formKey,
        //bch tele y9tar7 une  mot de psss auot
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
                hint: 'Your password',
                icon: Icons.lock_outline,
                controller: _password,
                password: true,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                onSubmitted: (_) => _submit(),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Password obligatoire';
                  }
                  return null;
                },
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () {
                    //kat-jib l-AuthNotifier (l-class li fiha l-logique: login, logout, clearError).
                    ref.read(authProvider.notifier).clearError();
                    context.go('/forgot-password');
                  },
                  child: const Text('Forgot password?'),
                ),
              ),
              const SizedBox(height: 12),
              LoadingButton(
                label: 'Sign in',
                loading: loading,
                onPressed: _submit,
              ),
              const SizedBox(height: 16),
              AuthSwitchLink(
                question: 'New to JobMatch AI?',
                action: 'Create an account',
                onTap: () {
                  ref.read(authProvider.notifier).clearError();
                  context.go('/register');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
