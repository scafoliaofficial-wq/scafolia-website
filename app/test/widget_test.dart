import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/core/router.dart';
import 'package:goldfish_aquarium/features/admin/admin_login_page.dart';
import 'package:goldfish_aquarium/features/admin/dashboard/dashboard_page.dart';
import 'package:goldfish_aquarium/features/admin/inventory/inventory_page.dart';
import 'package:goldfish_aquarium/features/admin/leads/leads_page.dart';
import 'package:goldfish_aquarium/features/cms/about_page.dart';
import 'package:goldfish_aquarium/features/cms/amc_page.dart';
import 'package:goldfish_aquarium/features/cms/portfolio_page.dart';
import 'package:goldfish_aquarium/features/home/home_page.dart';
import 'package:goldfish_aquarium/features/leads/contact_page.dart';
import 'package:goldfish_aquarium/features/admin/orders/orders_page.dart';
import 'package:goldfish_aquarium/features/admin/reviews/admin_reviews_page.dart';
import 'package:goldfish_aquarium/features/admin/cms/cms_home_page.dart';
import 'package:goldfish_aquarium/features/admin/theme/theme_admin_page.dart';
import 'package:goldfish_aquarium/features/reviews/reviews_page.dart';
import 'package:goldfish_aquarium/main.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  testWidgets('app boots to Home inside a ProviderScope', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: fakeBackendOverrides(),
        child: const GoldfishApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets('every route shows its name', (tester) async {
    final expected = <String, String>{'/does-not-exist': 'Not found'};

    await tester.pumpWidget(
      ProviderScope(
        overrides: fakeBackendOverrides(),
        child: const GoldfishApp(),
      ),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(GoldfishApp)),
    );
    final router = container.read(routerProvider);

    for (final entry in expected.entries) {
      router.go(entry.key);
      await tester.pumpAndSettle();
      expect(
        find.text('${entry.value} page'),
        findsOneWidget,
        reason: 'route ${entry.key}',
      );
    }

    // Routes that have a real page instead of the placeholder.
    router.go('/reviews');
    await tester.pumpAndSettle();
    expect(find.byType(ReviewsPage), findsOneWidget);
    router.go('/portfolio');
    await tester.pumpAndSettle();
    expect(find.byType(PortfolioPage), findsOneWidget);
    router.go('/amc');
    await tester.pumpAndSettle();
    expect(find.byType(AmcPage), findsOneWidget);
    router.go('/admin/login');
    await tester.pumpAndSettle();
    expect(find.byType(AdminLoginPage), findsOneWidget);
    router.go('/admin');
    await tester.pumpAndSettle();
    expect(find.byType(DashboardPage), findsOneWidget);
    router.go('/admin/leads');
    await tester.pumpAndSettle();
    expect(find.byType(LeadsPage), findsOneWidget);
    router.go('/admin/orders');
    await tester.pumpAndSettle();
    expect(find.byType(OrdersPage), findsOneWidget);
    router.go('/admin/reviews');
    await tester.pumpAndSettle();
    expect(find.byType(AdminReviewsPage), findsOneWidget);
    router.go('/admin/cms');
    await tester.pumpAndSettle();
    expect(find.byType(CmsHomePage), findsOneWidget);
    router.go('/admin/theme');
    await tester.pumpAndSettle();
    expect(find.byType(ThemeAdminPage), findsOneWidget);
    router.go('/admin/inventory');
    await tester.pumpAndSettle();
    expect(find.byType(InventoryPage), findsOneWidget);
    router.go('/about');
    await tester.pumpAndSettle();
    expect(find.byType(AboutPage), findsOneWidget);
    router.go('/contact');
    await tester.pumpAndSettle();
    expect(find.byType(ContactPage), findsOneWidget);
  });

  testWidgets('theme repaints when the database row changes', (tester) async {
    final changes = StreamController<Map<String, dynamic>>();
    addTearDown(changes.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: fakeBackendOverrides(changes: changes),
        child: const GoldfishApp(),
      ),
    );
    await tester.pumpAndSettle();

    Color primary() =>
        Theme.of(tester.element(find.byType(HomePage))).colorScheme.primary;
    expect(primary().toARGB32(), 0xFF0284C7);

    changes.add(themeRow(name: 'Koi', primary: '#DC2626'));
    await tester.pumpAndSettle();
    expect(primary().toARGB32(), 0xFFDC2626);
  });
}
