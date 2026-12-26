import 'package:flutter/semantics.dart' show OrdinalSortKey;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/theme/build_theme.dart';
import '../features/whatsapp/whatsapp_fab.dart';
import '../features/leads/callback_sheet.dart';
import '../features/leads/inquiry_models.dart';
import '../shared/app_network_image.dart';
import 'media/media_url.dart';
import 'responsive.dart';
import 'site_info.dart';
import '../shared/motion.dart';

class NavDestination {
  const NavDestination(this.label, this.path, this.icon);
  final String label;
  final String path;
  final IconData icon;
}

/// Every public page, in menu order.
const publicDestinations = <NavDestination>[
  NavDestination('Home', '/', Icons.home_outlined),
  NavDestination('Catalog', '/catalog', Icons.set_meal_outlined),
  NavDestination('Portfolio', '/portfolio', Icons.photo_library_outlined),
  NavDestination('Gallery', '/gallery', Icons.collections_outlined),
  NavDestination('Care plans', '/amc', Icons.build_outlined),
  NavDestination('About', '/about', Icons.person_outline),
  NavDestination('Reviews', '/reviews', Icons.star_outline),
  NavDestination('Contact', '/contact', Icons.chat_outlined),
];

bool _matches(String location, String path) => path == '/'
    ? location == '/'
    : location == path || location.startsWith('$path/');

/// Index of the destination whose page [location] belongs to, or -1.
int destinationIndexFor(String location, List<NavDestination> list) =>
    list.indexWhere((d) => _matches(location, d.path));

/// Logo mark + name in the top bar. Tapping it goes home.
class BrandTitle extends StatelessWidget {
  const BrandTitle({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${SiteInfo.name} home',
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => context.go('/'),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipOval(
                child: SizedBox(
                  width: 38,
                  height: 38,
                  child: AppNetworkImage(url: siteAssetUrl(SiteInfo.emblem)),
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: ExcludeSemantics(
                  child: Text(
                    SiteInfo.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: SiteColors.primary,
                      fontSize: 28,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Desktop nav item: an underline grows from the left on hover and keyboard
/// focus, and stays under the current page. Transform-only animation.
class _NavLink extends StatelessWidget {
  const _NavLink({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return HoverFocus(
      builder: (context, active) => Semantics(
        selected: selected,
        child: TextButton(
          onPressed: onPressed,
          style: TextButton.styleFrom(
            foregroundColor: selected ? scheme.primary : scheme.onSurface,
            overlayColor: Colors.transparent,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label),
              const SizedBox(height: 4),
              SizedBox(
                width: 24,
                height: 2,
                child: AnimatedScale(
                  scale: selected || active ? 1 : 0,
                  alignment: Alignment.centerLeft,
                  duration: Motion.fast,
                  curve: Curves.easeOut,
                  child: ColoredBox(color: scheme.primary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Frame for all public pages: top nav on desktop, bottom bar + drawer otherwise.
class PublicShell extends StatelessWidget {
  const PublicShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // With enlarged text the page links need more room than a small desktop
    // window has, so those visitors get the menu button instead.
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final fitsLinks =
        context.isDesktop &&
        MediaQuery.sizeOf(context).width >= Breakpoints.desktop * textScale;
    return Theme(
      data: publicTheme(Theme.of(context)),
      child: _FocusFromTop(
        location: location,
        child: fitsLinks
            ? _DesktopFrame(location, child)
            : _MobileFrame(location, child),
      ),
    );
  }
}

/// On every page change, moves keyboard focus to the top of the frame, as a
/// browser does on page load, so Tab continues through the header before
/// the page.
/// (Each page lives in a nested navigator whose focus scope would otherwise
/// keep Tab inside the page, putting the navigation last.)
class _FocusFromTop extends StatefulWidget {
  const _FocusFromTop({required this.location, required this.child});
  final String location;
  final Widget child;

  @override
  State<_FocusFromTop> createState() => _FocusFromTopState();
}

class _FocusFromTopState extends State<_FocusFromTop> {
  @override
  void initState() {
    super.initState();
    _reset();
  }

  @override
  void didUpdateWidget(_FocusFromTop old) {
    super.didUpdateWidget(old);
    if (old.location != widget.location) _reset();
  }

  // An invisible, zero-size anchor at the top-left takes focus; the next Tab
  // moves on to the header. Nothing is drawn, unlike focusing a real link.
  final _anchor = FocusNode(debugLabel: 'page-top', skipTraversal: true);

  void _reset() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _anchor.requestFocus();
  });

  @override
  void dispose() {
    _anchor.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      widget.child,
      Focus(focusNode: _anchor, child: const SizedBox.shrink()),
    ],
  );
}

class _DesktopFrame extends StatelessWidget {
  const _DesktopFrame(this.location, this.child);
  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selected = destinationIndexFor(location, publicDestinations);
    return _OrderedFocus(
      child: Scaffold(
        appBar: _focusOrder(
          1,
          AppBar(
            backgroundColor: scheme.surface,
            surfaceTintColor: Colors.transparent,
            scrolledUnderElevation: 0,
            title: const BrandTitle(),
            actions: [
              for (var i = 0; i < publicDestinations.length; i++)
                _NavLink(
                  label: publicDestinations[i].label,
                  selected: i == selected,
                  onPressed: () => context.go(publicDestinations[i].path),
                ),
              const SizedBox(width: 8),
              FilledButton.tonalIcon(
                onPressed: () => showCallbackSheet(context),
                icon: const Icon(Icons.phone_callback_outlined),
                label: const Text('Request Callback'),
              ),
              const SizedBox(width: 16),
            ],
          ),
        ),
        body: _focusOrderBody(2, child),
        floatingActionButton: _focusOrderBody(3, const WhatsAppFab()),
      ),
    );
  }
}

/// Keyboard order follows reading order: header, then page, then the chat
/// button. (Scaffold builds the body before the app bar, which would
/// otherwise put the navigation last.)
class _OrderedFocus extends StatelessWidget {
  const _OrderedFocus({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      FocusTraversalGroup(policy: OrderedTraversalPolicy(), child: child);
}

PreferredSizeWidget _focusOrder(double order, PreferredSizeWidget bar) =>
    PreferredSize(
      preferredSize: bar.preferredSize,
      child: _focusOrderBody(order, bar),
    );

/// Sets both orders: Flutter's own Tab order (FocusTraversalOrder) and the
/// accessibility order (sortKey), which the browser follows when a screen
/// reader has switched on Flutter's semantics.
Widget _focusOrderBody(double order, Widget child) => Semantics(
  sortKey: OrdinalSortKey(order),
  child: FocusTraversalOrder(
    order: NumericFocusOrder(order),
    child: FocusTraversalGroup(child: child),
  ),
);

/// Phones and tablets: a website-style header (logo, "Menu") over the
/// page, and a full-screen menu. No bottom tab bar or drawer, which made the
/// site read like an app.
class _MobileFrame extends StatelessWidget {
  const _MobileFrame(this.location, this.child);
  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _OrderedFocus(
      child: Scaffold(
        appBar: _focusOrder(
          1,
          AppBar(
            toolbarHeight: 64,
            backgroundColor: scheme.surface,
            surfaceTintColor: Colors.transparent,
            scrolledUnderElevation: 0,
            elevation: 0,
            automaticallyImplyLeading: false,
            titleSpacing: 16,
            shape: Border(
              bottom: BorderSide(color: scheme.outlineVariant, width: 0.5),
            ),
            title: const BrandTitle(),
            actions: [
              _MenuButton(onPressed: () => showSiteMenu(context, location)),
              const SizedBox(width: 8),
            ],
          ),
        ),
        body: _focusOrderBody(2, child),
        floatingActionButton: _focusOrderBody(3, const WhatsAppFab()),
      ),
    );
  }
}

class _MenuButton extends StatelessWidget {
  const _MenuButton({required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: 'Open menu',
      excludeSemantics: true,
      child: TextButton.icon(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: scheme.onSurface,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          textStyle: Theme.of(context).textTheme.labelLarge
              ?.copyWith(letterSpacing: 1.2, fontWeight: FontWeight.w600),
        ),
        icon: const Icon(Icons.menu, size: 22),
        label: const Text('MENU'),
      ),
    );
  }
}

/// Full-screen site menu (phones and tablets): the page links in the display
/// serif, staggering in, then the main actions. Closes with the Close
/// button, Esc, or by choosing a link.
Future<void> showSiteMenu(BuildContext context, String location) =>
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close menu',
      barrierColor: Colors.transparent,
      transitionDuration: reduceMotion(context)
          ? Duration.zero
          : const Duration(milliseconds: 420),
      pageBuilder: (dialogContext, animation, _) =>
          _SiteMenu(location: location, shellContext: context),
      transitionBuilder: (context, animation, _, child) => FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: child,
      ),
    );

class _SiteMenu extends StatelessWidget {
  const _SiteMenu({required this.location, required this.shellContext});
  final String location;

  /// Context outside the dialog, for navigating and opening sheets.
  final BuildContext shellContext;

  static const _ink = Color(SiteInfo.brandBlack);
  static const _gold = SiteColors.primary;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final route = ModalRoute.of(context)?.animation;
    final count = publicDestinations.length;

    void go(String path) {
      Navigator.of(context).pop();
      shellContext.go(path);
    }

    // Each line rises in on its own slice of the route animation.
    Widget stagger(int i, Widget child) {
      if (route == null) return child;
      final a = CurvedAnimation(
        parent: route,
        curve: Interval(
          (0.1 + i * 0.06).clamp(0, 0.8),
          (0.55 + i * 0.06).clamp(0.3, 1),
          curve: Motion.settle,
        ),
      );
      return AnimatedBuilder(
        animation: a,
        child: child,
        builder: (context, child) => Opacity(
          opacity: a.value,
          alwaysIncludeSemantics: true,
          child: Transform.translate(
            offset: Offset(0, (1 - a.value) * 18),
            child: child,
          ),
        ),
      );
    }

    return Material(
      color: _ink,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 64,
              child: Row(
                children: [
                  const SizedBox(width: 16),
                  Text(
                    SiteInfo.name.toUpperCase(),
                    style: t.titleMedium?.copyWith(
                      color: _gold,
                      letterSpacing: 4,
                      fontFamily: 'Cormorant',
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    autofocus: true,
                    onPressed: () => Navigator.of(context).pop(),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      minimumSize: const Size(48, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      textStyle: t.labelLarge?.copyWith(
                        letterSpacing: 1.2,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    icon: const Icon(Icons.close, size: 22),
                    label: const Text('CLOSE'),
                  ),
                  const SizedBox(width: 8),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
                children: [
                  for (var i = 0; i < count; i++)
                    stagger(
                      i,
                      _MenuLink(
                        label: publicDestinations[i].label,
                        current: _matches(location, publicDestinations[i].path),
                        onTap: () => go(publicDestinations[i].path),
                      ),
                    ),
                  const SizedBox(height: 32),
                  stagger(
                    count,
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton(
                        onPressed: () => go(
                          Uri(
                            path: '/contact',
                            queryParameters: {
                              'service':
                                  ServiceCategory.customAquascapeBuild.dbValue,
                            },
                          ).toString(),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: _gold,
                          foregroundColor: _ink,
                          minimumSize: const Size(48, 52),
                          padding: const EdgeInsets.symmetric(horizontal: 28),
                          textStyle: t.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        child: const Text('Plan your aquascape'),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  stagger(
                    count + 1,
                    Align(
                      alignment: Alignment.centerLeft,
                      child: ArrowLink(
                        label: 'Request a callback',
                        color: Colors.white,
                        onPressed: () {
                          Navigator.of(context).pop();
                          showCallbackSheet(shellContext);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  stagger(
                    count + 2,
                    Text(
                      'WhatsApp ${SiteInfo.phoneDisplay}\n${SiteInfo.tagline}',
                      style: t.bodyMedium?.copyWith(
                        color: Colors.white.withValues(alpha: 0.6),
                        height: 1.7,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One large page link in the menu; the current page is marked in gold.
class _MenuLink extends StatelessWidget {
  const _MenuLink({
    required this.label,
    required this.current,
    required this.onTap,
  });

  final String label;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    const gold = SiteColors.primary;
    return HoverFocus(
      builder: (context, active) => Semantics(
        selected: current,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Flexible(
                  child: AnimatedSlide(
                    offset: Offset(active ? 0.03 : 0, 0),
                    duration: Motion.fast,
                    child: Text(
                      label,
                      style: t.displaySmall?.copyWith(
                        color: current || active ? gold : Colors.white,
                        fontSize: 38,
                      ),
                    ),
                  ),
                ),
                if (current) ...[
                  const SizedBox(width: 12),
                  Container(width: 6, height: 6, color: gold),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
