import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/public_shell.dart' show NavDestination;
import '../../core/responsive.dart';
import 'admin_auth_repository.dart';
import 'leads/leads_repository.dart';

/// Admin menu, in order.
const adminDestinations = <NavDestination>[
  NavDestination.fixed('Dashboard', '/admin', Icons.dashboard_outlined),
  NavDestination.fixed(
    'Inventory',
    '/admin/inventory',
    Icons.inventory_2_outlined,
  ),
  NavDestination.fixed('Leads', '/admin/leads', Icons.contact_phone_outlined),
  NavDestination.fixed('Orders', '/admin/orders', Icons.receipt_long_outlined),
  NavDestination.fixed(
    'Quotations',
    '/admin/quotations',
    Icons.request_quote_outlined,
  ),
  NavDestination.fixed('Reviews', '/admin/reviews', Icons.star_outline),
  NavDestination.fixed(
    'Campaigns',
    '/admin/campaigns',
    Icons.campaign_outlined,
  ),
  NavDestination.fixed(
    'Website change',
    '/admin/cms',
    Icons.edit_note_outlined,
  ),
];

/// Index of the menu entry that [location] belongs to, or -1.
/// "Dashboard" (`/admin`) only matches exactly; the rest match nested paths too.
int adminIndexFor(String location) {
  for (var i = 0; i < adminDestinations.length; i++) {
    final p = adminDestinations[i].path;
    if (p == '/admin'
        ? location == p
        : (location == p || location.startsWith('$p/'))) {
      return i;
    }
  }
  return -1;
}

const _leadsPath = '/admin/leads';

/// The menu icon, with the unread-lead count on the Leads entry.
class _NavIcon extends StatelessWidget {
  const _NavIcon(this.dest, this.unread);
  final NavDestination dest;
  final int unread;

  @override
  Widget build(BuildContext context) {
    final icon = Icon(dest.icon);
    if (dest.path != _leadsPath || unread <= 0) return icon;
    return Badge(
      key: const Key('leads-badge'),
      label: Text(unread > 99 ? '99+' : '$unread'),
      child: icon,
    );
  }
}

/// Frame for every admin page: side navigation on desktop, a drawer on
/// smaller screens, and a Sign out button in both.
class AdminShell extends ConsumerWidget {
  const AdminShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final router = GoRouter.of(context);
    try {
      await ref.read(adminAuthRepositoryProvider).signOut();
    } catch (_) {
      // Even if the server call fails, leave the admin area.
    }
    router.go('/admin/login');
  }

  // Dialogs opened from here take this theme along: on a phone they get
  // nearly the full width for their forms.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        dialogTheme: theme.dialogTheme.copyWith(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 24,
          ),
        ),
      ),
      child: _frame(context, ref),
    );
  }

  Widget _frame(BuildContext context, WidgetRef ref) {
    final selected = adminIndexFor(location);
    final unread = ref.watch(unreadLeadCountProvider).value ?? 0;
    // A new lead should show up in the list without a manual refresh.
    ref.listen(unreadLeadCountProvider, (prev, next) {
      if (prev?.value != next.value) ref.invalidate(adminLeadsProvider);
    });
    final signOut = TextButton.icon(
      key: const Key('admin-sign-out'),
      onPressed: () => _signOut(context, ref),
      icon: const Icon(Icons.logout),
      label: const Text('Sign out'),
    );

    if (context.isDesktop) {
      return Scaffold(
        body: Row(
          children: [
            SizedBox(
              width: 220,
              child: Material(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                child: SafeArea(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
                        child: Text(
                          'Admin',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      Expanded(
                        child: ListView(
                          children: [
                            for (var i = 0; i < adminDestinations.length; i++)
                              ListTile(
                                leading: _NavIcon(adminDestinations[i], unread),
                                title: Text(adminDestinations[i].label),
                                selected: i == selected,
                                onTap: () =>
                                    context.go(adminDestinations[i].path),
                              ),
                          ],
                        ),
                      ),
                      Padding(padding: const EdgeInsets.all(8), child: signOut),
                    ],
                  ),
                ),
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(child: child),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        leading: Builder(
          builder: (c) => IconButton(
            tooltip: 'Open navigation menu',
            icon: Badge(
              key: const Key('menu-badge'),
              isLabelVisible: unread > 0,
              label: Text(unread > 99 ? '99+' : '$unread'),
              child: const Icon(Icons.menu),
            ),
            onPressed: () => Scaffold.of(c).openDrawer(),
          ),
        ),
        title: Text(
          selected == -1 ? 'Admin' : adminDestinations[selected].label,
        ),
      ),
      drawer: Drawer(
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  children: [
                    for (var i = 0; i < adminDestinations.length; i++)
                      ListTile(
                        leading: _NavIcon(adminDestinations[i], unread),
                        title: Text(adminDestinations[i].label),
                        selected: i == selected,
                        onTap: () {
                          Navigator.of(context).pop();
                          context.go(adminDestinations[i].path);
                        },
                      ),
                  ],
                ),
              ),
              Padding(padding: const EdgeInsets.all(8), child: signOut),
            ],
          ),
        ),
      ),
      body: child,
    );
  }
}
