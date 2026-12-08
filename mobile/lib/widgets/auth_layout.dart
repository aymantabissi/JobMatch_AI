import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/responsive.dart';
import '../core/theme.dart';
import 'app_logo.dart';

/// Shared layout for login / register.
/// - Desktop: brand panel on the left, form on the right.
/// - Tablet: form inside a centered card.
/// - Mobile: full-width form.
class AuthLayout extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;

  const AuthLayout({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final split = context.screenWidth >= 900;

    final form = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!split) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: AppLogo(onTap: () => context.go('/onboarding')),
          ),
          const SizedBox(height: 32),
        ],
        Text(title, style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: const TextStyle(fontSize: 15, color: AppColors.muted),
        ),
        const SizedBox(height: 28),
        child,
      ],
    );

    final formArea = Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: context.isMobile ? 20 : 32,
          vertical: 32,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: context.isMobile || split
              ? form
              : Card(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: form,
                  ),
                ),
        ),
      ),
    );

    return Scaffold(
      backgroundColor:
          context.isMobile || split ? AppColors.surface : AppColors.background,
      body: SafeArea(
        child: split
            ? Row(
                children: [
                  const Expanded(flex: 5, child: _BrandPanel()),
                  Expanded(flex: 6, child: formArea),
                ],
              )
            : formArea,
      ),
    );
  }
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.navy, AppColors.primary],
        ),
      ),
      padding: const EdgeInsets.all(48),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppLogo(light: true, onTap: () => context.go('/onboarding')),
          const Spacer(),
          const Text(
            'Find the job that\nfits your life.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 40,
              height: 1.15,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Smart matching between candidates and recruiters, '
            'powered by AI.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.8),
              fontSize: 17,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 36),
          const _Point('Personalised job recommendations'),
          const _Point('Apply in a few clicks'),
          const _Point('Recruiters get ranked, matched profiles'),
          const Spacer(),
          Text(
            '© ${DateTime.now().year} JobMatch AI',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.6)),
          ),
        ],
      ),
    );
  }
}

class _Point extends StatelessWidget {
  final String text;
  const _Point(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check, color: Colors.white, size: 16),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "─── or ───" style separator with a text link under auth forms.
class AuthSwitchLink extends StatelessWidget {
  final String question;
  final String action;
  final VoidCallback onTap;

  const AuthSwitchLink({
    super.key,
    required this.question,
    required this.action,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(question, style: const TextStyle(color: AppColors.muted)),
        TextButton(onPressed: onTap, child: Text(action)),
      ],
    );
  }
}
