import 'package:material_ui/material_ui.dart';

import '../core/responsive.dart';
import '../core/theme.dart';
import '../core/toast.dart';
import 'app_logo.dart';
import 'notification_bell.dart';
import 'user_dropdown.dart';

class ShellDestination {
  final IconData icon;
  final IconData selectedIcon;
  final String label;

  const ShellDestination(this.icon, this.selectedIcon, this.label);
}

/// Logged-in layout:
/// - tablet/desktop: top header with nav links + account menu
/// - mobile: compact header + bottom NavigationBar
class AppShell extends StatelessWidget {
  final List<ShellDestination> destinations;
  final int selectedIndex;
  final Widget body;
  final Widget? headerAction;

  /// Called when another tab is chosen. If null, a "coming soon" toast shows.
  final void Function(BuildContext context, int index)? onNavigate;

  const AppShell({
    super.key,
    required this.destinations,
    required this.body,
    this.selectedIndex = 0,
    this.headerAction,
    this.onNavigate,
  });

  void _onSelect(BuildContext context, int index) {
    if (index == selectedIndex) return;
    if (onNavigate != null) {
      onNavigate!(context, index);
      return;
    }
    showToast(
      ScaffoldMessenger.of(context),
      '${destinations[index].label}: coming soon',
    );
  }

  @override
  Widget build(BuildContext context) {
    // Top nav links need room: only on desktop. Mobile + tablet use a
    // bottom navigation bar instead.
    final mobile = !context.isDesktop;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        // Tabs are not a "back" navigation: never show a back arrow here.
        automaticallyImplyLeading: false,
        titleSpacing: context.pagePadding,
        title: Row(
          children: [
            const Flexible(child: AppLogo(size: 20)),
            if (!mobile) ...[
              const SizedBox(width: 32),
              for (var i = 0; i < destinations.length; i++)
                _NavLink(
                  label: destinations[i].label,
                  selected: i == selectedIndex,
                  onTap: () => _onSelect(context, i),
                ),
            ],
          ],
        ),
        actions: [
          if (headerAction != null && !context.isMobile) ...[
            headerAction!,
            const SizedBox(width: 16),
          ],
          const NotificationBell(),
          const SizedBox(width: 4),
          const UserDropdown(),
          SizedBox(width: context.pagePadding),
        ],
      ),
      body: body,
      bottomNavigationBar: mobile
          ? DecoratedBox(
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: AppColors.divider)),
              ),
              child: NavigationBar(
                height: 64,
                selectedIndex: selectedIndex,
                onDestinationSelected: (i) => _onSelect(context, i),
                destinations: [
                  for (final d in destinations)
                    NavigationDestination(
                      icon: Icon(d.icon),
                      selectedIcon: Icon(d.selectedIcon, color: AppColors.primary),
                      label: d.label,
                    ),
                ],
              ),
            )
          : null,
    );
  }
}

class _NavLink extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavLink({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? AppColors.primary : Colors.transparent,
              width: 3,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: selected ? AppColors.ink : AppColors.muted,
          ),
        ),
      ),
    );
  }
}
