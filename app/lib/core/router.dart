import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/admin/admin_guard.dart';
import '../features/admin/admin_screens.dart' deferred as admin;
import '../features/campaigns/campaign_page.dart';
import '../features/catalog/catalog_page.dart';
import '../features/home/home_page.dart';
import '../features/cms/about_page.dart';
import '../features/cms/amc_page.dart';
import '../features/cms/portfolio_page.dart';
import '../features/gallery/gallery_page.dart';
import '../features/leads/contact_page.dart';
import '../features/leads/visitor_prompt.dart';
import '../features/reviews/reviews_page.dart';
import '../features/catalog/item_detail_page.dart';
import 'admin_screen.dart';
import 'deferred_screen.dart';
import 'public_shell.dart';
import 'seo/page_meta.dart';
import 'text/site_text.dart';

/// Shown for addresses that do not exist.
class NotFoundPage extends StatelessWidget {
  const NotFoundPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: Center(child: Text(tx('general.not_found'))),
    );
  }
}

/// Where to go after signing in. Only paths inside /admin are accepted, so a
/// crafted `?from=` link cannot send someone to another site.
String safeAdminRedirect(String? from) {
  if (from == null ||
      !from.startsWith('/admin') ||
      from.startsWith('/admin/login') ||
      from.startsWith('/admin/mfa')) {
    return '/admin';
  }
  return from;
}

/// The admin screens live in a deferred library: visitors to the public site
/// never download them. The first admin page shows a spinner while it loads.
final _adminLibrary = DeferredLibrary(admin.loadLibrary);

Widget _admin(AdminScreen screen, GoRouterState state) => DeferredScreen(
  library: _adminLibrary,
  builder: () => admin.buildAdminScreen(screen, state),
);

List<RouteBase> buildRoutes() => _routes(PopupWatcher());

List<RouteBase> _routes(PopupWatcher popups) => [
  // Public pages share one frame (top nav on desktop, bottom bar on mobile).
  ShellRoute(
    observers: [popups],
    builder: (context, state, child) =>
        PublicShell(location: state.uri.path, popups: popups, child: child),
    routes: [
      GoRoute(path: '/', builder: (context, state) => const HomePage()),
      GoRoute(
        path: '/catalog',
        builder: (context, state) => CatalogPage(
          key: ValueKey(state.uri.query),
          initialCategoryId: state.uri.queryParameters['category'],
        ),
        routes: [
          GoRoute(
            path: ':id',
            builder: (context, state) =>
                ItemDetailPage(idOrSlug: state.pathParameters['id']!),
          ),
        ],
      ),
      // The site had a cart once; old links and bookmarks go to the products.
      GoRoute(path: '/cart', redirect: (context, state) => '/catalog'),
      GoRoute(
        path: '/portfolio',
        builder: (context, state) => const PortfolioPage(),
      ),
      GoRoute(
        path: '/gallery',
        builder: (context, state) => const GalleryPage(),
      ),
      GoRoute(
        path: '/offers/:slug',
        builder: (context, state) => CampaignPage(
          key: ValueKey(state.pathParameters['slug']),
          slug: state.pathParameters['slug']!,
        ),
      ),
      GoRoute(path: '/amc', builder: (context, state) => const AmcPage()),
      GoRoute(path: '/about', builder: (context, state) => const AboutPage()),
      GoRoute(
        path: '/reviews',
        builder: (context, state) => const ReviewsPage(),
      ),
      GoRoute(
        path: '/contact',
        builder: (context, state) => ContactPage(
          key: ValueKey(state.uri.query),
          initialService: state.uri.queryParameters['service'],
          initialMessage: state.uri.queryParameters['message'],
        ),
      ),
    ],
  ),
  GoRoute(
    path: '/admin/login',
    builder: (context, state) => _admin(AdminScreen.login, state),
  ),
  GoRoute(
    path: '/admin/mfa',
    builder: (context, state) => _admin(AdminScreen.mfaChallenge, state),
  ),
  GoRoute(
    path: '/admin/mfa/enroll',
    builder: (context, state) => _admin(AdminScreen.mfaEnroll, state),
  ),
  // Signed-in admin pages share the side-nav frame.
  ShellRoute(
    builder: (context, state, child) => DeferredScreen(
      library: _adminLibrary,
      builder: () => admin.buildAdminShell(state.uri.path, child),
    ),
    routes: [
      GoRoute(
        path: '/admin',
        builder: (context, state) => _admin(AdminScreen.dashboard, state),
      ),
      GoRoute(
        path: '/admin/inventory',
        builder: (context, state) => _admin(AdminScreen.inventory, state),
        routes: [
          GoRoute(
            path: 'new',
            builder: (context, state) =>
                _admin(AdminScreen.inventoryNew, state),
          ),
          // Must come before ':id' or it would be read as an item id.
          GoRoute(
            path: 'categories',
            builder: (context, state) =>
                _admin(AdminScreen.inventoryCategories, state),
          ),
          GoRoute(
            path: 'forecast',
            builder: (context, state) =>
                _admin(AdminScreen.inventoryForecast, state),
          ),
          GoRoute(
            path: ':id',
            builder: (context, state) =>
                _admin(AdminScreen.inventoryItem, state),
          ),
        ],
      ),
      GoRoute(
        path: '/admin/leads',
        builder: (context, state) => _admin(AdminScreen.leads, state),
        routes: [
          GoRoute(
            path: ':id',
            builder: (context, state) => _admin(AdminScreen.leadDetail, state),
          ),
        ],
      ),
      GoRoute(
        path: '/admin/orders',
        builder: (context, state) => _admin(AdminScreen.orders, state),
        routes: [
          GoRoute(
            path: 'new',
            builder: (context, state) => _admin(AdminScreen.orderNew, state),
          ),
          GoRoute(
            path: ':id',
            builder: (context, state) => _admin(AdminScreen.orderDetail, state),
          ),
        ],
      ),
      GoRoute(
        path: '/admin/quotations',
        builder: (context, state) => _admin(AdminScreen.quotations, state),
        routes: [
          GoRoute(
            path: 'new',
            builder: (context, state) =>
                _admin(AdminScreen.quotationNew, state),
          ),
          GoRoute(
            path: 'clients',
            builder: (context, state) =>
                _admin(AdminScreen.quotationClients, state),
          ),
          GoRoute(
            path: ':id',
            builder: (context, state) =>
                _admin(AdminScreen.quotationDetail, state),
            routes: [
              GoRoute(
                path: 'edit',
                builder: (context, state) =>
                    _admin(AdminScreen.quotationEdit, state),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/admin/reviews',
        builder: (context, state) => _admin(AdminScreen.reviews, state),
      ),
      GoRoute(
        path: '/admin/campaigns',
        builder: (context, state) => _admin(AdminScreen.campaigns, state),
        routes: [
          GoRoute(
            path: 'new',
            builder: (context, state) => _admin(AdminScreen.campaignNew, state),
          ),
          GoRoute(
            path: ':id',
            builder: (context, state) =>
                _admin(AdminScreen.campaignEdit, state),
          ),
        ],
      ),
      GoRoute(
        path: '/admin/cms',
        builder: (context, state) => _admin(AdminScreen.cms, state),
        routes: [
          GoRoute(
            path: 'about',
            builder: (context, state) => _admin(AdminScreen.cmsAbout, state),
          ),
          GoRoute(
            path: 'portfolio',
            builder: (context, state) =>
                _admin(AdminScreen.cmsPortfolio, state),
          ),
          GoRoute(
            path: 'gallery',
            builder: (context, state) => _admin(AdminScreen.cmsGallery, state),
          ),
          GoRoute(
            path: 'amc',
            builder: (context, state) => _admin(AdminScreen.cmsAmc, state),
          ),
          GoRoute(
            path: 'transformations',
            builder: (context, state) =>
                _admin(AdminScreen.cmsTransformations, state),
          ),
          GoRoute(
            path: 'text',
            builder: (context, state) => _admin(AdminScreen.cmsText, state),
          ),
          GoRoute(
            path: 'hero',
            builder: (context, state) => _admin(AdminScreen.cmsHero, state),
          ),
          GoRoute(
            path: 'home-video',
            builder: (context, state) =>
                _admin(AdminScreen.cmsHomeVideo, state),
          ),
        ],
      ),
    ],
  ),
];
final routerProvider = Provider<GoRouter>((ref) {
  final gate = ref.watch(adminGateProvider);
  final refresh = AuthRefresh(
    ref.watch(authChangesProvider),
    onChange: gate.reset,
  );
  ref.onDispose(refresh.dispose);
  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) => gate.redirectFor(state.uri),
    routes: buildRoutes(),
    errorBuilder: (context, state) => const NotFoundPage(),
  );
  ref.onDispose(router.dispose);

  // Keep the tab title and meta tags in step with the current route.
  void updateMeta() {
    final uri = router.routeInformationProvider.value.uri;
    ref.read(pageMetaApplierProvider)(metaForPath(uri.path));
  }

  router.routeInformationProvider.addListener(updateMeta);
  siteText.addListener(updateMeta);
  ref.onDispose(() {
    router.routeInformationProvider.removeListener(updateMeta);
    siteText.removeListener(updateMeta);
  });
  updateMeta();
  return router;
});
