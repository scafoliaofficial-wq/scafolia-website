import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/core/public_shell.dart';
import 'package:goldfish_aquarium/features/admin/admin_login_page.dart';
import 'package:goldfish_aquarium/core/router.dart';
import 'package:goldfish_aquarium/features/catalog/catalog_page.dart';
import 'package:goldfish_aquarium/features/cms/about_page.dart';
import 'package:goldfish_aquarium/features/leads/callback_sheet.dart';
import 'package:goldfish_aquarium/main.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

// The test font is far wider than the site's own, so desktop tests use a wide
// window to fit the header links.
const desktopWidth = 1600.0;

Future<void> pumpApp(WidgetTester tester, double width) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: fakeBackendOverrides(),
      child: const GoldfishApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('index helpers', () {
    test('destinationIndexFor matches nested paths but not prefixes', () {
      expect(destinationIndexFor('/', publicDestinations), 0);
      expect(destinationIndexFor('/catalog/abc', publicDestinations), 1);
      expect(destinationIndexFor('/catalogue', publicDestinations), -1);
      expect(destinationIndexFor('/contact', publicDestinations), 7);
    });
  });

  testWidgets('desktop shows the top nav and navigates', (tester) async {
    await pumpApp(tester, desktopWidth);
    expect(find.byType(NavigationBar), findsNothing);
    for (final d in publicDestinations) {
      expect(find.widgetWithText(TextButton, d.label), findsOneWidget);
    }

    await tester.tap(find.widgetWithText(TextButton, 'Catalog'));
    await tester.pumpAndSettle();
    expect(find.byType(CatalogPage), findsOneWidget);
  });

  testWidgets('desktop Request Callback button opens the callback sheet', (
    tester,
  ) async {
    await pumpApp(tester, desktopWidth);
    await tester.tap(find.text('Request Callback'));
    await tester.pumpAndSettle();
    expect(find.byType(CallbackSheet), findsOneWidget);
  });

  testWidgets('enlarged text on a small desktop gets the menu button', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpApp(tester, 1100);
    expect(find.text('MENU'), findsOneWidget);
  });

  testWidgets('no cart anywhere; an old /cart link opens the products', (
    tester,
  ) async {
    await pumpApp(tester, 400);
    expect(find.byIcon(Icons.shopping_cart_outlined), findsNothing);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(GoldfishApp)),
    );
    container.read(routerProvider).go('/cart');
    await tester.pumpAndSettle();
    expect(find.byType(CatalogPage), findsOneWidget);
  });

  testWidgets('mobile has a website header, no bottom tab bar', (tester) async {
    await pumpApp(tester, 400);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(Drawer), findsNothing);
    expect(find.text('MENU'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Catalog'), findsNothing);
  });

  testWidgets('mobile menu lists every page and navigates', (tester) async {
    await pumpApp(tester, 400);
    await tester.tap(find.text('MENU'));
    await tester.pumpAndSettle();
    for (final d in publicDestinations) {
      expect(find.text(d.label), findsWidgets, reason: d.label);
    }

    await tester.tap(find.text('About'));
    await tester.pumpAndSettle();
    expect(find.byType(AboutPage), findsOneWidget);
    expect(find.text('CLOSE'), findsNothing); // menu closed after navigating
  });

  testWidgets('mobile menu Request a callback opens the callback sheet', (
    tester,
  ) async {
    await pumpApp(tester, 400);
    await tester.tap(find.text('MENU'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Request a callback'));
    await tester.pumpAndSettle();
    expect(find.byType(CallbackSheet), findsOneWidget);
  });

  testWidgets('mobile menu closes with the Close button', (tester) async {
    await pumpApp(tester, 400);
    await tester.tap(find.text('MENU'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CLOSE'));
    await tester.pumpAndSettle();
    expect(find.text('CLOSE'), findsNothing);
  });

  testWidgets('admin routes are outside the public shell', (tester) async {
    await pumpApp(tester, 400);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(GoldfishApp)),
    );
    container.read(routerProvider).go('/admin/login');
    await tester.pumpAndSettle();
    expect(find.byType(AdminLoginPage), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });
}
