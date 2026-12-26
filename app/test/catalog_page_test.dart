import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:goldfish_aquarium/features/catalog/catalog_page.dart';
import 'package:goldfish_aquarium/features/catalog/widgets/item_card.dart';
import 'package:goldfish_aquarium/shared/state_views.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

Map<String, dynamic> row(String id, String name, {String cat = 'c1'}) => {
  'id': id,
  'category_id': cat,
  'name': name,
  'slug': name.toLowerCase(),
  'kind': 'livestock',
  'base_price': 100,
  'stock_status': 'in_stock',
};

final categories = [
  {
    'id': 'c1',
    'name': 'Goldfish',
    'slug': 'goldfish',
    'kind': 'livestock',
    'sort_order': 1,
  },
  {
    'id': 'c2',
    'name': 'Food',
    'slug': 'food',
    'kind': 'dry_goods',
    'sort_order': 2,
  },
];

Future<void> pumpPage(
  WidgetTester tester,
  FakeCatalogSource src, {
  double width = 1000,
}) async {
  tester.view.physicalSize = Size(width, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (c, s) => const Scaffold(body: CatalogPage()),
      ),
      GoRoute(
        path: '/catalog/:slug',
        builder: (c, s) => Text('detail ${s.pathParameters['slug']}'),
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
  testWidgets('shows a card per item and category chips', (tester) async {
    final src = FakeCatalogSource(
      categoryRows: categories,
      itemRows: [row('1', 'Oranda'), row('2', 'Ranchu')],
      imageRows: [
        {'id': 'm', 'item_id': '1', 'path': 'items/a.webp', 'is_primary': true},
      ],
    );
    await pumpPage(tester, src);
    expect(find.byType(ItemCard), findsNWidgets(2));
    expect(find.text('Oranda'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'All'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Food'), findsOneWidget);
  });

  testWidgets('a card shows the lowest size price, as the item page does', (
    tester,
  ) async {
    Map<String, dynamic> size(String id, int price) => {
      'id': id,
      'item_id': '1',
      'label': id,
      'price': price,
      'stock_status': 'in_stock',
    };
    final src = FakeCatalogSource(
      itemRows: [
        {...row('1', 'Tetra'), 'base_price': null},
      ],
      variantRowsForList: [size('Pack of 12', 780), size('Pack of 6', 420)],
    );
    await pumpPage(tester, src);
    expect(find.text('From ₹420'), findsOneWidget);
    expect(find.text('Price on Request'), findsNothing);
  });

  testWidgets('picking a category filters the query', (tester) async {
    final src = FakeCatalogSource(
      categoryRows: categories,
      itemRows: [row('1', 'Oranda')],
    );
    await pumpPage(tester, src);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Food'));
    await tester.pumpAndSettle();
    expect(src.itemQueries.last['categoryId'], 'c2');

    await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
    await tester.pumpAndSettle();
    expect(src.itemQueries.last['categoryId'], isNull);
  });

  testWidgets('search is debounced: one query after typing stops', (
    tester,
  ) async {
    final src = FakeCatalogSource(itemRows: [row('1', 'Oranda')]);
    await pumpPage(tester, src);
    final before = src.itemQueries.length;

    await tester.enterText(find.byType(TextField), 'o');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(TextField), 'or');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(TextField), 'ora');
    await tester.pump(const Duration(milliseconds: 100));
    expect(src.itemQueries.length, before); // nothing sent yet

    await tester.pump(searchDebounce);
    await tester.pumpAndSettle();
    expect(src.itemQueries.length, before + 1);
    expect(src.itemQueries.last['namePattern'], '%ora%');
  });

  testWidgets('no matches shows a message and Clear filters resets', (
    tester,
  ) async {
    final src = FakeCatalogSource(categoryRows: categories);
    await pumpPage(tester, src);
    expect(find.text('No items in the catalog yet.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump(searchDebounce);
    await tester.pumpAndSettle();
    expect(find.text('No items match your search.'), findsOneWidget);

    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    expect(find.text('No items in the catalog yet.'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
  });

  testWidgets('failure shows a friendly error and Retry recovers', (
    tester,
  ) async {
    final src = FakeCatalogSource(
      itemRows: [row('1', 'Oranda')],
      failItems: true,
    );
    await pumpPage(tester, src);
    expect(find.byType(ErrorView), findsOneWidget);
    expect(find.textContaining('StateError'), findsNothing);

    src.failItems = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byType(ItemCard), findsOneWidget);
  });

  testWidgets('tapping a card goes to its detail page by slug', (tester) async {
    final src = FakeCatalogSource(itemRows: [row('1', 'Oranda')]);
    await pumpPage(tester, src);
    await tester.tap(find.byType(ItemCard));
    await tester.pumpAndSettle();
    expect(find.text('detail oranda'), findsOneWidget);
  });

  testWidgets('phone width lays out without overflow', (tester) async {
    final src = FakeCatalogSource(
      categoryRows: categories,
      itemRows:
          [for (var i = 0; i < 6; i++) row('$i', 'Fancy goldfish number $i')]
              .map(
                (r) => {
                  ...r,
                  'badges': ['Quarantined (30-Day Protocol)', 'Captive-Bred'],
                },
              )
              .toList(),
    );
    await pumpPage(tester, src, width: 360);
    expect(tester.takeException(), isNull);
  });
}
