import 'package:flutter/semantics.dart' show OrdinalSortKey;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/campaigns/campaign_sections.dart';
import '../features/campaigns/campaign_slot.dart';
import '../features/theme/build_theme.dart';
import '../features/whatsapp/whatsapp_fab.dart';
import '../features/leads/callback_sheet.dart';
import '../features/leads/inquiry_models.dart';
import '../features/leads/visitor_prompt.dart';
import '../shared/app_network_image.dart';
import '../shared/brand_wordmark.dart';
import 'media/media_url.dart';
import 'responsive.dart';
import 'site_info.dart';
import '../shared/motion.dart';
import 'text/site_text.dart';

class NavDestination {
  /// [_text] is a website text key, so the admin can reword the label.
  const NavDestination(this._text, this.path, this.icon) : _fixed = false;

  /// With a plain label, for the admin's own menu.
  const NavDestination.fixed(this._text, this.path, this.icon) : _fixed = true;

  final String _text;
  final bool _fixed;
  String get label => _fixed ? _text : tx(_text);
  final String path;
  final IconData icon;
}

/// Every public page, in menu order.
const publicDestinations = <NavDestination>[
  NavDestination('nav.home', '/', Icons.home_outlined),
  NavDestination('nav.catalog', '/catalog', Icons.set_meal_outlined),
  NavDestination('nav.portfolio', '/portfolio', Icons.photo_library_outlined),
  NavDestination('nav.gallery', '/gallery', Icons.collections_outlined),
  NavDestination('nav.amc', '/amc', Icons.build_outlined),
  NavDestination('nav.about', '/about', Icons.person_outline),
  NavDestination('nav.reviews', '/reviews', Icons.star_outline),
  NavDestination('nav.contact', '/contact', Icons.chat_outlined),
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
      label: tx('a11y.home', {'name': SiteInfo.name}),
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
              const Flexible(
                child: ExcludeSemantics(child: BrandWordmark(height: 20)),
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
  const PublicShell({
    super.key,
    required this.location,
    required this.child,
    this.popups,
  });

  final String location;
  final Widget child;

  /// Pop-ups open inside the page area, so the visitor form can wait for them.
  final PopupWatcher? popups;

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
        child: VisitorPrompt(
          location: location,
          popups: popups,
          // Always a column, so a strip that appears or closes does not
          // rebuild the page below it.
          child: Column(
            children: [
              if (location == '/') const CampaignStrip(),
              Expanded(
                key: const ValueKey('frame'),
                child: fitsLinks
                    ? _DesktopFrame(location, child)
                    : _MobileFrame(location, child),
              ),
            ],
          ),
        ),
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

/// The chat button, with the campaign's hanging tag above it.
Widget _corner(String location) =>
    CampaignSlot(location: location, chat: const WhatsAppFab());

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
                label: Text(tx('nav.callback_button')),
              ),
              const SizedBox(width: 16),
            ],
          ),
        ),
        body: _focusOrderBody(2, child),
        floatingActionButton: _focusOrderBody(3, _corner(location)),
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
        floatingActionButton: _focusOrderBody(3, _corner(location)),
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
      label: tx('a11y.open_menu'),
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
        label: Text(tx('nav.menu')),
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
      barrierLabel: tx('a11y.close_menu'),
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
                  const Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: BrandWordmark(height: 20),
                    ),
                  ),
                  const SizedBox(width: 8),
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
                    label: Text(tx('nav.close')),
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
                        child: Text(tx('cta.primary')),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  stagger(
                    count + 1,
                    Align(
                      alignment: Alignment.centerLeft,
                      child: ArrowLink(
                        label: tx('nav.callback_link'),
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
                      '${tx('nav.whatsapp', {'phone': SiteInfo.phoneDisplay})}\n'
                      '${SiteInfo.tagline}',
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
