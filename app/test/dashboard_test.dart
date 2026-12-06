import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:goldfish_aquarium/features/admin/dashboard/dashboard_page.dart';
import 'package:goldfish_aquarium/features/admin/dashboard/dashboard_repository.dart';
import 'package:goldfish_aquarium/features/admin/inventory/admin_inventory_repository.dart';
import 'package:material_ui/material_ui.dart';

Map<String, dynamic> item(
  String id,
  int stock, {
  List<int> variants = const [],
  int level = 3,
}) => {
  'id': id,
  'name': id,
  'slug': id,
  'kind': 'livestock',
  'stock_quantity': stock,
  'low_stock_threshold': level,
  'is_published': true,
  'price_on_request': false,
  'catalog_variants': [
    for (final v in variants) {'stock_quantity': v},
  ],
};

class Counts {
  int leads = 5, reviews = 2, orders = 7;
  Object? failLeads;
  DateTime? leadsSince, ordersSince;
}

DashboardRepository repo(Counts c, {DateTime? now}) => DashboardRepository(
  countLeadsSince: (since) async {
    c.leadsSince = since;
    if (c.failLeads != null) throw c.failLeads!;
    return c.leads;
  },
  countPendingReviews: () async => c.reviews,
  countOrdersSince: (since) async {
    c.ordersSince = since;
    return c.orders;
  },
  now: now == null ? null : () => now,
);

Future<GoRouter> pump(
  WidgetTester tester,
  Counts c, {
  List<Map<String, dynamic>> items = const [],
  double width = 1400,
}) async {
  await tester.binding.setSurfaceSize(Size(width, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (c, s) => const Scaffold(body: DashboardPage()),
      ),
      GoRoute(
        path: '/admin/inventory',
        builder: (c, s) => const Text('inventory page'),
      ),
      GoRoute(
        path: '/admin/leads',
        builder: (c, s) => const Text('leads page'),
      ),
      GoRoute(
        path: '/admin/reviews',
        builder: (c, s) => const Text('reviews page'),
      ),
      GoRoute(
        path: '/admin/orders',
        builder: (c, s) => const Text('orders page'),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        dashboardRepositoryProvider.overrideWithValue(repo(c)),
        adminInventoryRepositoryProvider.overrideWithValue(
          AdminInventoryRepository(() async => items),
        ),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

String valueOf(WidgetTester t, String key) => t
    .widget<Text>(
      find
          .descendant(of: find.byKey(Key(key)), matching: find.byType(Text))
          .at(1),
    )
    .data!;

void main() {
  group('time windows', () {
    test('startOfDay is local midnight', () {
      expect(startOfDay(DateTime(2026, 3, 4, 15, 30)), DateTime(2026, 3, 4));
    });
    test('startOfWeek is Monday at midnight', () {
      expect(
        startOfWeek(DateTime(2026, 3, 4, 9)),
        DateTime(2026, 3, 2),
      ); // Wed -> Mon
      expect(
        startOfWeek(DateTime(2026, 3, 2, 0, 1)),
        DateTime(2026, 3, 2),
      ); // Mon itself
      expect(
        startOfWeek(DateTime(2026, 3, 8, 23, 59)),
        DateTime(2026, 3, 2),
      ); // Sun
    });
    test('month boundaries are handled', () {
      expect(
        startOfWeek(DateTime(2026, 3, 1)),
        DateTime(2026, 2, 23),
      ); // Sun Mar 1
    });
    test('the repository asks for counts since the right moments', () async {
      final c = Counts();
      final r = repo(c, now: DateTime(2026, 3, 4, 15));
      await r.leadsToday();
      await r.ordersThisWeek();
      expect(c.leadsSince, DateTime(2026, 3, 4));
      expect(c.ordersSince, DateTime(2026, 3, 2));
    });
  });

  testWidgets('shows the four numbers', (tester) async {
    await pump(
      tester,
      Counts(),
      items: [item('ok', 20), item('low', 2), item('out', 0), item('out2', 0)],
    );
    expect(valueOf(tester, 'kpi-stock'), '3'); // 1 low + 2 out
    expect(find.text('2 out of stock'), findsOneWidget);
    expect(valueOf(tester, 'kpi-leads'), '5');
    expect(valueOf(tester, 'kpi-reviews'), '2');
    expect(valueOf(tester, 'kpi-orders'), '7');
  });

  testWidgets('no stock problems: shows 0 and no out-of-stock line', (
    tester,
  ) async {
    await pump(tester, Counts(), items: [item('ok', 20)]);
    expect(valueOf(tester, 'kpi-stock'), '0');
    expect(find.textContaining('out of stock'), findsNothing);
  });

  testWidgets('variant items count by their variants', (tester) async {
    await pump(
      tester,
      Counts(),
      items: [
        item('v', 0, variants: [1, 40]),
      ],
    );
    expect(valueOf(tester, 'kpi-stock'), '1');
  });

  testWidgets(
    'one failing card does not break the others, and tapping it retries',
    (tester) async {
      final c = Counts()..failLeads = Exception('offline');
      await pump(tester, c);
      expect(find.text('Could not load. Tap to retry.'), findsOneWidget);
      expect(valueOf(tester, 'kpi-reviews'), '2');
      c.failLeads = null;
      await tester.tap(find.byKey(const Key('kpi-leads')));
      await tester.pumpAndSettle();
      expect(valueOf(tester, 'kpi-leads'), '5');
      expect(find.text('Could not load. Tap to retry.'), findsNothing);
    },
  );

  testWidgets('each card opens its page', (tester) async {
    final router = await pump(tester, Counts());
    for (final (key, page) in [
      ('kpi-stock', 'inventory page'),
      ('kpi-leads', 'leads page'),
      ('kpi-reviews', 'reviews page'),
      ('kpi-orders', 'orders page'),
    ]) {
      router.go('/');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
      expect(find.text(page), findsOneWidget, reason: key);
    }
  });

  testWidgets('Refresh reloads the numbers', (tester) async {
    final c = Counts();
    await pump(tester, c);
    c.leads = 9;
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    expect(valueOf(tester, 'kpi-leads'), '9');
  });
}
