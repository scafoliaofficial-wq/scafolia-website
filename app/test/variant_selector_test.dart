import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:goldfish_aquarium/features/catalog/catalog_models.dart';
import 'package:goldfish_aquarium/features/catalog/item_detail_page.dart';
import 'package:goldfish_aquarium/features/catalog/widgets/stock_badge.dart';
import 'package:goldfish_aquarium/features/catalog/widgets/variant_selector.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

Variant v(
  String id,
  String label, {
  double? price,
  bool onRequest = false,
  StockStatus stock = StockStatus.inStock,
}) => Variant(
  id: id,
  itemId: 'i',
  label: label,
  price: price,
  priceOnRequest: onRequest,
  stockStatus: stock,
);

CatalogItem item({double? price = 450, bool onRequest = false}) => CatalogItem(
  id: 'i',
  name: 'X',
  slug: 'x',
  kind: ItemKind.livestock,
  basePrice: price,
  priceOnRequest: onRequest,
  stockStatus: StockStatus.inStock,
);

class VariantSource extends FakeCatalogSource {
  VariantSource(this.variantRows);
  final List<Map<String, dynamic>> variantRows;

  @override
  Future<Map<String, dynamic>?> itemBySlug(String slug) async => {
    'id': 'i1',
    'name': 'Oranda',
    'slug': 'oranda',
    'kind': 'livestock',
    'stock_status': 'in_stock',
    'base_price': null,
  };

  @override
  Future<List<Map<String, dynamic>>> variants(String itemId) async =>
      variantRows;
}

Map<String, dynamic> vrow(
  String id,
  String label,
  num? price, {
  String stock = 'in_stock',
  int order = 0,
}) => {
  'id': id,
  'item_id': 'i1',
  'label': label,
  'price': price,
  'sort_order': order,
  'stock_status': stock,
};

Future<void> pumpDetail(WidgetTester tester, VariantSource src) async {
  tester.view.physicalSize = const Size(1000, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (c, s) =>
            const Scaffold(body: ItemDetailPage(idOrSlug: 'oranda')),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: fakeBackendOverrides(catalog: src),
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('defaultVariant', () {
    test('none for empty', () => expect(defaultVariant([]), isNull));
    test('first purchasable one', () {
      final a = v('a', '2in', stock: StockStatus.outOfStock);
      final b = v('b', '3in', stock: StockStatus.lowStock);
      expect(defaultVariant([a, b])!.id, 'b');
    });
    test('falls back to the first when everything is sold out', () {
      final a = v('a', '2in', stock: StockStatus.outOfStock);
      final b = v('b', '3in', stock: StockStatus.outOfStock);
      expect(defaultVariant([a, b])!.id, 'a');
    });
  });

  group('variantPriceLabel', () {
    test(
      'own price',
      () => expect(variantPriceLabel(item(), v('a', 'x', price: 300)), '₹300'),
    );
    test(
      'no own price uses the item price',
      () => expect(variantPriceLabel(item(price: 450), v('a', 'x')), '₹450'),
    );
    test('variant price on request wins over a number', () {
      expect(
        variantPriceLabel(item(), v('a', 'x', price: 300, onRequest: true)),
        'Price on Request',
      );
    });
    test('item price on request wins', () {
      expect(
        variantPriceLabel(item(onRequest: true), v('a', 'x', price: 300)),
        'Price on Request',
      );
    });
    test(
      'nothing priced -> Price on Request',
      () => expect(
        variantPriceLabel(item(price: null), v('a', 'x')),
        'Price on Request',
      ),
    );
  });

  testWidgets('selector renders nothing without variants', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: VariantSelector(
          variants: const [],
          selectedId: null,
          onSelected: (_) {},
        ),
      ),
    );
    expect(find.byType(ChoiceChip), findsNothing);
  });

  testWidgets('sold-out sizes are marked', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VariantSelector(
            variants: [
              v('a', '2 in'),
              v('b', '5 in', stock: StockStatus.outOfStock),
            ],
            selectedId: 'a',
            onSelected: (_) {},
          ),
        ),
      ),
    );
    expect(find.text('2 in'), findsOneWidget);
    expect(find.text('5 in · sold out'), findsOneWidget);
  });

  testWidgets('picking a size updates the price and stock badge', (
    tester,
  ) async {
    await pumpDetail(
      tester,
      VariantSource([
        vrow('a', '2 in', 300, order: 1),
        vrow('b', '5 in', 900, stock: 'low_stock', order: 2),
        vrow('c', 'Pair', 1500, stock: 'out_of_stock', order: 3),
      ]),
    );
    // preselected: first size
    expect(find.text('₹300'), findsOneWidget);
    expect(find.text('In stock'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, '5 in'));
    await tester.pumpAndSettle();
    expect(find.text('₹900'), findsOneWidget);
    expect(find.text('Only a few left'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Pair · sold out'));
    await tester.pumpAndSettle();
    expect(find.text('₹1,500'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(StockBadge),
        matching: find.text('Out of stock'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('sold-out first size: a purchasable one is preselected', (
    tester,
  ) async {
    await pumpDetail(
      tester,
      VariantSource([
        vrow('a', '2 in', 300, stock: 'out_of_stock', order: 1),
        vrow('b', '5 in', 900, order: 2),
      ]),
    );
    expect(find.text('₹900'), findsOneWidget);
    expect(find.text('In stock'), findsOneWidget);
  });
}
