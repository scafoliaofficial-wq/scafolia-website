import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/admin/inventory/admin_inventory_repository.dart';
import 'package:goldfish_aquarium/features/admin/inventory/admin_item.dart';
import 'package:goldfish_aquarium/features/admin/inventory/inventory_page.dart';
import 'package:material_ui/material_ui.dart';

AdminItem item({
  int stock = 10,
  int threshold = 3,
  List<int> variants = const [],
}) => AdminItem(
  id: 'x',
  name: 'X',
  slug: 'x',
  kind: 'livestock',
  stockQuantity: stock,
  lowStockThreshold: threshold,
  isPublished: true,
  priceOnRequest: false,
  variantStocks: variants,
);

Map<String, dynamic> row(
  String id,
  String name,
  int stock, {
  int threshold = 3,
  List<int> variants = const [],
}) => {
  'id': id,
  'name': name,
  'slug': name.toLowerCase(),
  'kind': 'livestock',
  'stock_quantity': stock,
  'low_stock_threshold': threshold,
  'is_published': true,
  'price_on_request': false,
  'base_price': 10,
  'catalog_variants': [
    for (final v in variants) {'stock_quantity': v},
  ],
};

Future<void> pump(WidgetTester tester, List<Map<String, dynamic>> rows) async {
  await tester.binding.setSurfaceSize(const Size(1200, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        adminInventoryRepositoryProvider.overrideWithValue(
          AdminInventoryRepository(() async => rows),
        ),
      ],
      child: const MaterialApp(home: Scaffold(body: InventoryPage())),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('stockLevel without variants', () {
    test('out at 0, low at or below the level, OK above', () {
      expect(item(stock: 0).stockLevel, StockLevel.out);
      expect(item(stock: 1).stockLevel, StockLevel.low);
      expect(
        item(stock: 3).stockLevel,
        StockLevel.low,
      ); // equal to the level counts as low
      expect(item(stock: 4).stockLevel, StockLevel.ok);
    });
    test('a level of 0 means only an empty shelf is flagged', () {
      expect(item(stock: 1, threshold: 0).stockLevel, StockLevel.ok);
      expect(item(stock: 0, threshold: 0).stockLevel, StockLevel.out);
    });
  });

  group('stockLevel with variants (the item\'s own stock is ignored)', () {
    test('out only when every variant is empty', () {
      expect(item(stock: 50, variants: [0, 0]).stockLevel, StockLevel.out);
      expect(
        item(stock: 0, variants: [0, 5]).stockLevel,
        StockLevel.low,
      ); // one empty variant
    });
    test('low when any variant is at or below the level', () {
      expect(item(stock: 0, variants: [2, 20]).stockLevel, StockLevel.low);
      expect(item(stock: 0, variants: [20, 30]).stockLevel, StockLevel.ok);
    });
  });

  final rows = [
    row('ok', 'Healthy', 20),
    row('low', 'Running low', 2),
    row('out', 'Gone', 0),
    row('var', 'Has variants', 0, variants: [1, 30]),
  ];

  testWidgets('chips show counts for each filter', (tester) async {
    await pump(tester, rows);
    expect(find.text('All (4)'), findsOneWidget);
    expect(
      find.text('Low stock (2)'),
      findsOneWidget,
    ); // Running low + Has variants
    expect(find.text('Out of stock (1)'), findsOneWidget);
  });

  testWidgets('badges appear only on low and out items', (tester) async {
    await pump(tester, rows);
    expect(find.byKey(const Key('level-ok')), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const Key('level-low')),
        matching: find.text('Low'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('level-out')),
        matching: find.text('Out'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('level-var')), findsOneWidget);
  });

  testWidgets('Low stock filter hides everything else', (tester) async {
    await pump(tester, rows);
    await tester.tap(find.byKey(const Key('filter-low')));
    await tester.pumpAndSettle();
    expect(find.text('Running low'), findsOneWidget);
    expect(find.text('Has variants'), findsOneWidget);
    expect(find.text('Healthy'), findsNothing);
    expect(find.text('Gone'), findsNothing);
  });

  testWidgets('Out of stock filter, then back to All', (tester) async {
    await pump(tester, rows);
    await tester.tap(find.byKey(const Key('filter-out')));
    await tester.pumpAndSettle();
    expect(find.text('Gone'), findsOneWidget);
    expect(find.text('Healthy'), findsNothing);
    await tester.tap(find.byKey(const Key('filter-all')));
    await tester.pumpAndSettle();
    expect(find.text('Healthy'), findsOneWidget);
  });

  testWidgets('a filter with no matches says so', (tester) async {
    await pump(tester, [row('ok', 'Healthy', 20)]);
    await tester.tap(find.byKey(const Key('filter-low')));
    await tester.pumpAndSettle();
    expect(find.text('No items match this filter.'), findsOneWidget);
    expect(find.text('Low stock (0)'), findsOneWidget);
  });
}
