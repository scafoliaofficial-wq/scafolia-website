import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:goldfish_aquarium/features/admin/analytics/forecast_page.dart';
import 'package:goldfish_aquarium/features/admin/analytics/forecast_repository.dart';
import 'package:goldfish_aquarium/features/admin/analytics/forecast_row.dart';
import 'package:goldfish_aquarium/features/admin/inventory/admin_inventory_repository.dart';
import 'package:goldfish_aquarium/features/admin/inventory/inventory_page.dart';
import 'package:material_ui/material_ui.dart';

Map<String, dynamic> row(
  String id,
  String label, {
  int stock = 10,
  num v7 = 1,
  num v30 = 1,
  num? dso,
  int lead = 7,
  int buffer = 2,
  int restock = 0,
}) => {
  'item_id': id,
  'variant_id': null,
  'label': label,
  'stock_quantity': stock,
  'v7': v7,
  'v30': v30,
  'days_until_stockout': dso,
  'lead_time_days': lead,
  'safety_buffer': buffer,
  'suggested_restock': restock,
};

ForecastRow r({num? dso, int lead = 7, int restock = 0}) =>
    ForecastRow.fromJson(row('x', 'X', dso: dso, lead: lead, restock: restock));

void main() {
  group('urgency', () {
    test('no days-until-stockout means no recent sales', () {
      expect(r(dso: null).urgency, Urgency.noSales);
      expect(r(dso: null, restock: 5).urgency, Urgency.noSales);
    });
    test('critical when stock lasts no longer than the lead time', () {
      expect(r(dso: 0).urgency, Urgency.critical);
      expect(r(dso: 7).urgency, Urgency.critical); // equal counts
      expect(r(dso: 3.5, lead: 7).urgency, Urgency.critical);
    });
    test('soon when under twice the lead time or a reorder is suggested', () {
      expect(r(dso: 7.1).urgency, Urgency.soon);
      expect(r(dso: 14).urgency, Urgency.soon);
      expect(r(dso: 30, restock: 3).urgency, Urgency.soon);
    });
    test('ok when stock comfortably outlasts the lead time', () {
      expect(r(dso: 14.1).urgency, Urgency.ok);
      expect(r(dso: 60, lead: 7).urgency, Urgency.ok);
    });
    test('the lead time of that item is used', () {
      expect(r(dso: 20, lead: 30).urgency, Urgency.critical);
      expect(r(dso: 20, lead: 3).urgency, Urgency.ok);
    });
    test('ranks put critical first and no-sales last', () {
      expect(
        [Urgency.noSales, Urgency.ok, Urgency.critical, Urgency.soon]
          ..sort((a, b) => a.rank.compareTo(b.rank)),
        [Urgency.critical, Urgency.soon, Urgency.ok, Urgency.noSales],
      );
    });
  });

  test('fromJson accepts numbers as text and missing values', () {
    final f = ForecastRow.fromJson({
      'item_id': 'i',
      'label': 'A',
      'stock_quantity': 4,
      'v7': '0.5',
      'v30': '0.25',
      'days_until_stockout': '8.00',
      'suggested_restock': 3,
    });
    expect(f.v7, 0.5);
    expect(f.daysUntilStockout, 8.0);
    expect(f.leadTimeDays, 7); // the view's default when missing
    expect(f.safetyBuffer, 2);
    expect(ForecastRow.fromJson({'item_id': 'i'}).daysUntilStockout, isNull);
  });

  test('formatters', () {
    expect(formatRate(0), '0');
    expect(formatRate(0.5714), '0.57');
    expect(formatDays(null), '-');
    expect(formatDays(12.345), '12.3');
  });

  Future<void> pump(
    WidgetTester tester,
    Future<List<Map<String, dynamic>>> Function() rows,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          forecastRepositoryProvider.overrideWithValue(
            ForecastRepository(rows),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: ForecastPage())),
      ),
    );
    await tester.pumpAndSettle();
  }

  final rows = [
    row('ok', 'Plenty', dso: 60, stock: 120),
    row('crit', 'Nearly gone', dso: 2, stock: 3, restock: 20),
    row('none', 'Never sells', dso: null, v7: 0, v30: 0),
    row('soon', 'Getting low', dso: 10, stock: 20, restock: 4),
  ];

  testWidgets('sorted most urgent first with colored labels', (tester) async {
    await pump(tester, () async => rows);
    double y(String t) => tester.getTopLeft(find.text(t)).dy;
    expect(y('Nearly gone'), lessThan(y('Getting low')));
    expect(y('Getting low'), lessThan(y('Plenty')));
    expect(y('Plenty'), lessThan(y('Never sells')));
    expect(find.text('Critical'), findsOneWidget);
    expect(find.text('Soon'), findsOneWidget);
    expect(find.text('No recent sales'), findsOneWidget);
  });

  testWidgets('shows days left, rates and the suggested reorder', (
    tester,
  ) async {
    await pump(
      tester,
      () async => [
        row('crit', 'Nearly gone', dso: 2.5, v7: 1.2345, restock: 20),
      ],
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('dso-crit-null'))).data,
      '2.5',
    );
    expect(find.text('1.23'), findsOneWidget);
    expect(find.text('20'), findsOneWidget);
    expect(find.text('7 d'), findsOneWidget);
  });

  testWidgets('Needs action keeps only critical and soon', (tester) async {
    await pump(tester, () async => rows);
    expect(find.text('All (4)'), findsOneWidget);
    expect(find.text('Needs action (2)'), findsOneWidget);
    await tester.tap(find.byKey(const Key('forecast-filter-needsAction')));
    await tester.pumpAndSettle();
    expect(find.text('Nearly gone'), findsOneWidget);
    expect(find.text('Getting low'), findsOneWidget);
    expect(find.text('Plenty'), findsNothing);
    expect(find.text('Never sells'), findsNothing);
  });

  testWidgets('empty and error states', (tester) async {
    await pump(tester, () async => []);
    expect(find.text('Nothing to forecast yet.'), findsOneWidget);
    // A fresh tree: a new ProviderScope would otherwise reuse the old state.
    await tester.pumpWidget(const SizedBox());
    await pump(tester, () async => throw Exception('x'));
    expect(find.text('Could not load the data.'), findsOneWidget);
  });

  testWidgets('inventory page links to the forecast', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final router = GoRouter(
      initialLocation: '/admin/inventory',
      routes: [
        GoRoute(
          path: '/admin/inventory',
          builder: (c, s) => const Scaffold(body: InventoryPage()),
          routes: [
            GoRoute(
              path: 'forecast',
              builder: (c, s) => const Scaffold(body: ForecastPage()),
            ),
            GoRoute(path: ':id', builder: (c, s) => const Text('item form')),
          ],
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminInventoryRepositoryProvider.overrideWithValue(
            AdminInventoryRepository(() async => []),
          ),
          forecastRepositoryProvider.overrideWithValue(
            ForecastRepository(() async => []),
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-forecast')));
    await tester.pumpAndSettle();
    expect(find.text('Stock forecast'), findsOneWidget);
    expect(find.text('item form'), findsNothing);
  });
}
