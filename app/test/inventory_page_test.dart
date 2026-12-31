import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/admin/inventory/admin_inventory_repository.dart';
import 'package:goldfish_aquarium/features/admin/inventory/admin_item.dart';
import 'package:goldfish_aquarium/features/admin/inventory/inventory_page.dart';
import 'package:material_ui/material_ui.dart';

Map<String, dynamic> row(
  String id,
  String name, {
  int stock = 5,
  bool published = true,
  num? price = 100,
  bool por = false,
  Object? variants,
  String? category = 'Goldfish',
}) => {
  'id': id,
  'name': name,
  'slug': name.toLowerCase(),
  'kind': 'livestock',
  'stock_quantity': stock,
  'low_stock_threshold': 3,
  'is_published': published,
  'price_on_request': por,
  'base_price': price,
  'sku': null,
  'categories': category == null ? null : {'name': category},
  'catalog_variants': variants,
};

Future<void> pump(
  WidgetTester tester,
  AdminItemRows rows, {
  Size size = const Size(1200, 900),
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        adminInventoryRepositoryProvider.overrideWithValue(
          AdminInventoryRepository(rows),
        ),
      ],
      child: const MaterialApp(home: Scaffold(body: InventoryPage())),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('AdminItem.fromJson', () {
    test('maps fields, category and variant totals', () {
      final i = AdminItem.fromJson(
        row(
          '1',
          'Oranda',
          stock: 7,
          variants: [
            {'stock_quantity': 2},
            {'stock_quantity': 4},
          ],
        ),
      );
      expect(i.categoryName, 'Goldfish');
      expect(i.stockQuantity, 7);
      expect(i.variantCount, 2);
      expect(i.variantStockTotal, 6);
      expect(i.kindLabel, 'Livestock');
    });

    test('tolerates missing category, variants and price', () {
      final i = AdminItem.fromJson(row('1', 'X', category: null, price: null));
      expect(i.categoryName, isNull);
      expect(i.basePrice, isNull);
      expect(i.variantCount, 0);
    });
  });

  testWidgets('lists every item including drafts, with raw stock', (
    tester,
  ) async {
    await pump(
      tester,
      () async => [
        row('1', 'Oranda', stock: 12),
        row('2', 'Ranchu', stock: 0, published: false),
      ],
    );
    expect(find.text('Oranda'), findsOneWidget);
    expect(find.text('Ranchu'), findsOneWidget);
    expect(find.text('Draft'), findsOneWidget);
    expect(find.text('Published'), findsOneWidget);
    expect(find.byKey(const Key('stock-1')), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('stock-1'))).data, '12');
    expect(tester.widget<Text>(find.byKey(const Key('stock-2'))).data, '0');
  });

  testWidgets('shows prices, price on request and variants summary', (
    tester,
  ) async {
    await pump(
      tester,
      () async => [
        row('1', 'Oranda', price: 1250),
        row('2', 'Ranchu', por: true),
        row(
          '3',
          'Comet',
          variants: [
            {'stock_quantity': 3},
            {'stock_quantity': 1},
          ],
        ),
      ],
    );
    expect(find.text('₹1,250'), findsOneWidget);
    expect(find.text('Price on Request'), findsOneWidget);
    expect(find.text('2 (4 in stock)'), findsOneWidget);
  });

  testWidgets('starts sorted by name and can sort by stock', (tester) async {
    await pump(
      tester,
      () async => [row('1', 'Zebra', stock: 1), row('2', 'Apple', stock: 9)],
    );
    expect(
      tester.getTopLeft(find.text('Apple')).dy,
      lessThan(tester.getTopLeft(find.text('Zebra')).dy),
    );
    await tester.tap(find.text('Stock'));
    await tester.pump();
    expect(
      tester.getTopLeft(find.text('Zebra')).dy,
      lessThan(tester.getTopLeft(find.text('Apple')).dy),
    );
  });

  testWidgets('empty list', (tester) async {
    await pump(tester, () async => []);
    expect(find.text('No items yet.'), findsOneWidget);
  });

  testWidgets('error shows retry and recovers', (tester) async {
    var fail = true;
    await pump(tester, () async {
      if (fail) throw Exception('offline');
      return [row('1', 'Oranda')];
    });
    expect(find.text('Could not load the data.'), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Oranda'), findsOneWidget);
  });

  testWidgets('phone: the title stays on one line and every button fits', (
    tester,
  ) async {
    await pump(
      tester,
      () async => [row('1', 'Oranda')],
      size: const Size(360, 740),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.text('Inventory')).height, lessThan(60));
    for (final button in [
      find.byKey(const Key('add-item')),
      find.byKey(const Key('open-forecast')),
      find.byKey(const Key('manage-categories')),
      find.byTooltip('Refresh'),
    ]) {
      expect(tester.getRect(button).right, lessThanOrEqualTo(360));
    }
  });
}
