import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/core/router.dart';
import 'package:goldfish_aquarium/features/admin/admin_auth_repository.dart';
import 'package:goldfish_aquarium/features/admin/admin_login_page.dart';
import 'package:goldfish_aquarium/features/admin/admin_shell.dart';
import 'package:goldfish_aquarium/features/admin/leads/leads_page.dart';
import 'package:goldfish_aquarium/features/admin/cms/cms_home_page.dart';
import 'package:goldfish_aquarium/main.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

Future<ProviderContainer> pumpAdmin(
  WidgetTester tester,
  double width, {
  Future<void> Function()? signOut,
  String start = '/admin',
  Stream<List<Map<String, dynamic>>>? unread,
}) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...fakeBackendOverrides(unread: unread),
        adminAuthRepositoryProvider.overrideWithValue(
          AdminAuthRepository(
            signIn: (_, _) async {},
            signOut: signOut ?? () async {},
            hasSession: () => true,
          ),
        ),
      ],
      child: const GoldfishApp(),
    ),
  );
  await tester.pumpAndSettle();
  final c = ProviderScope.containerOf(tester.element(find.byType(GoldfishApp)));
  c.read(routerProvider).go(start);
  await tester.pumpAndSettle();
  return c;
}

void main() {
  test('the theme is set in code, so the menu has no Theme entry', () {
    expect(adminDestinations.map((d) => d.label), isNot(contains('Theme')));
    expect(adminIndexFor('/admin/theme'), -1);
  });

  group('adminIndexFor', () {
    test('matches each page', () {
      expect(adminIndexFor('/admin'), 0);
      expect(adminIndexFor('/admin/inventory'), 1);
      expect(adminIndexFor('/admin/quotations/7/edit'), 4);
      expect(adminIndexFor('/admin/campaigns/new'), 6);
      expect(adminIndexFor('/admin/cms'), 7);
    });
    test('nested pages belong to their section; Dashboard is exact only', () {
      expect(adminIndexFor('/admin/leads/123'), 2);
      expect(adminIndexFor('/admin/unknown'), -1);
      expect(adminIndexFor('/admin/inventoryx'), -1);
    });
  });

  testWidgets('desktop: side nav lists every section and navigates', (
    tester,
  ) async {
    await pumpAdmin(tester, 1400);
    expect(find.byType(Drawer), findsNothing);
    for (final d in adminDestinations) {
      expect(find.widgetWithText(ListTile, d.label), findsOneWidget);
    }
    await tester.tap(find.widgetWithText(ListTile, 'Leads'));
    await tester.pumpAndSettle();
    expect(find.byType(LeadsPage), findsOneWidget);
    expect(
      tester.widget<ListTile>(find.widgetWithText(ListTile, 'Leads')).selected,
      isTrue,
    );
    expect(
      tester
          .widget<ListTile>(find.widgetWithText(ListTile, 'Dashboard'))
          .selected,
      isFalse,
    );
  });

  testWidgets('mobile: menu is a drawer and the title follows the page', (
    tester,
  ) async {
    await pumpAdmin(tester, 400, start: '/admin/orders');
    expect(find.widgetWithText(AppBar, 'Orders'), findsOneWidget);
    expect(
      find.widgetWithText(ListTile, 'Orders'),
      findsNothing,
    ); // drawer closed

    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Website change'));
    await tester.pumpAndSettle();
    expect(find.byType(CmsHomePage), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Website change'), findsOneWidget);
  });

  testWidgets('public shell is not shown around admin pages', (tester) async {
    await pumpAdmin(tester, 1400);
    expect(find.text('ScaFolia'), findsNothing);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('Sign out signs out and returns to the login page', (
    tester,
  ) async {
    var signedOut = 0;
    await pumpAdmin(tester, 1400, signOut: () async => signedOut++);
    await tester.tap(find.byKey(const Key('admin-sign-out')));
    await tester.pumpAndSettle();
    expect(signedOut, 1);
    expect(find.byType(AdminLoginPage), findsOneWidget);
  });

  testWidgets('Sign out still leaves the admin area if the server call fails', (
    tester,
  ) async {
    await pumpAdmin(
      tester,
      1400,
      signOut: () async => throw Exception('offline'),
    );
    await tester.tap(find.byKey(const Key('admin-sign-out')));
    await tester.pumpAndSettle();
    expect(find.byType(AdminLoginPage), findsOneWidget);
  });

  group('unread leads badge', () {
    Finder leadsBadge() => find.descendant(
      of: find.widgetWithText(ListTile, 'Leads'),
      matching: find.byKey(const Key('leads-badge')),
    );

    testWidgets('no badge when nothing is unread', (tester) async {
      await pumpAdmin(tester, 1400);
      expect(find.byKey(const Key('leads-badge')), findsNothing);
    });

    testWidgets('shows the count and follows live changes', (tester) async {
      final ctl = StreamController<List<Map<String, dynamic>>>();
      addTearDown(ctl.close);
      await pumpAdmin(tester, 1400, unread: ctl.stream);
      ctl.add([
        {'id': 'a'},
        {'id': 'b'},
      ]);
      await tester.pumpAndSettle();
      expect(leadsBadge(), findsOneWidget);
      expect(
        find.descendant(of: leadsBadge(), matching: find.text('2')),
        findsOneWidget,
      );
      ctl.add([
        {'id': 'a'},
        {'id': 'b'},
        {'id': 'c'},
      ]);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: leadsBadge(), matching: find.text('3')),
        findsOneWidget,
      );
      ctl.add([]);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('leads-badge')), findsNothing);
    });

    testWidgets('large counts are capped', (tester) async {
      await pumpAdmin(
        tester,
        1400,
        unread: Stream.value([
          for (var i = 0; i < 120; i++) {'id': '$i'},
        ]),
      );
      expect(find.text('99+'), findsOneWidget);
    });

    testWidgets('a stream error keeps the page working with no badge', (
      tester,
    ) async {
      await pumpAdmin(tester, 1400, unread: Stream.error(Exception('x')));
      expect(find.byKey(const Key('leads-badge')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('mobile: the menu button carries the badge', (tester) async {
      await pumpAdmin(
        tester,
        500,
        unread: Stream.value([
          {'id': 'a'},
        ]),
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('menu-badge')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      expect(leadsBadge(), findsOneWidget);
    });
  });
}
