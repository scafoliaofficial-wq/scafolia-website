import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:goldfish_aquarium/features/catalog/catalog_models.dart';
import 'package:goldfish_aquarium/features/catalog/item_detail_page.dart';
import 'package:goldfish_aquarium/features/catalog/widgets/trust_badge_chip.dart';
import 'package:goldfish_aquarium/shared/state_views.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

class DetailSource extends FakeCatalogSource {
  DetailSource({this.item, this.variantRows = const [], this.imgs = const []});
  final Map<String, dynamic>? item;
  final List<Map<String, dynamic>> variantRows;
  final List<Map<String, dynamic>> imgs;
  bool fail = false;

  @override
  Future<Map<String, dynamic>?> itemBySlug(String slug) async {
    if (fail) throw StateError('offline');
    return slug == 'oranda' ? item : null;
  }

  @override
  Future<List<Map<String, dynamic>>> variants(String itemId) async =>
      variantRows;

  @override
  Future<List<Map<String, dynamic>>> images(String itemId) async => imgs;
}

final full = {
  'id': 'i1',
  'name': 'Red Oranda',
  'slug': 'oranda',
  'kind': 'livestock',
  'description': 'A hardy, fancy goldfish with a bright red hood.',
  'base_price': 450,
  'sku': 'GF-1',
  'pack_spec': '1 fish',
  'badges': ['Captive-Bred'],
  'stock_status': 'low_stock',
};

Future<void> pumpDetail(
  WidgetTester tester,
  DetailSource src, {
  String id = 'oranda',
  double width = 1000,
}) async {
  tester.view.physicalSize = Size(width, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (c, s) => Scaffold(body: ItemDetailPage(idOrSlug: id)),
      ),
      GoRoute(path: '/catalog', builder: (c, s) => const Text('catalog list')),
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
  testWidgets('shows name, badge, price, stock, description and specs', (
    tester,
  ) async {
    await pumpDetail(tester, DetailSource(item: full));
    expect(find.text('Red Oranda'), findsOneWidget);
    expect(find.byType(TrustBadgeChip), findsOneWidget);
    expect(find.text('₹450'), findsOneWidget);
    expect(find.text('Only a few left'), findsOneWidget);
    expect(find.textContaining('bright red hood'), findsOneWidget);
    expect(find.text('Livestock'), findsOneWidget);
    expect(find.text('GF-1'), findsOneWidget);
    expect(find.text('1 fish'), findsOneWidget);
    // Display only: nothing to buy or add.
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('first available variant is preselected and its price shown', (
    tester,
  ) async {
    final src = DetailSource(
      item: {...full, 'base_price': null},
      variantRows: [
        {
          'id': 'a',
          'item_id': 'i1',
          'label': '2in',
          'price': 300,
          'stock_status': 'in_stock',
        },
        {
          'id': 'b',
          'item_id': 'i1',
          'label': '5in',
          'price': 900,
          'stock_status': 'in_stock',
        },
      ],
    );
    await pumpDetail(tester, src);
    expect(find.text('₹300'), findsOneWidget);
  });

  testWidgets('missing optional fields are left out, not shown blank', (
    tester,
  ) async {
    final minimal = {
      'id': 'i2',
      'name': 'Plain',
      'slug': 'oranda',
      'kind': 'dry_goods',
      'stock_status': 'in_stock',
    };
    await pumpDetail(tester, DetailSource(item: minimal));
    expect(find.text('About this item'), findsNothing);
    expect(find.text('SKU'), findsNothing);
    expect(find.text('Pack size'), findsNothing);
    expect(find.text('Supplies & equipment'), findsOneWidget);
    expect(find.text('Price on Request'), findsOneWidget);
  });

  testWidgets('unknown item shows not-available with a way back', (
    tester,
  ) async {
    await pumpDetail(tester, DetailSource(item: full), id: 'ghost');
    expect(find.text('This item is not available any more.'), findsOneWidget);
    await tester.tap(find.text('Back to catalog'));
    await tester.pumpAndSettle();
    expect(find.text('catalog list'), findsOneWidget);
  });

  testWidgets('load failure shows a friendly error and Retry recovers', (
    tester,
  ) async {
    final src = DetailSource(item: full)..fail = true;
    await pumpDetail(tester, src);
    expect(find.byType(ErrorView), findsOneWidget);
    src.fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Red Oranda'), findsOneWidget);
  });

  for (final w in [360.0, 1000.0]) {
    testWidgets('lays out without overflow at width $w', (tester) async {
      final src = DetailSource(
        item: {
          ...full,
          'name': 'A very long goldfish name that wraps onto several lines on a phone',
          'badges': [
            'Quarantined (30-Day Protocol)',
            'Captive-Bred',
            'Limited Import',
          ],
        },
      );
      await pumpDetail(tester, src, width: w);
      expect(tester.takeException(), isNull);
    });
  }

  test('specRows omits blank values', () {
    final item = CatalogItem(
      id: 'x',
      name: 'x',
      slug: 'x',
      kind: ItemKind.livestock,
      sku: '  ',
      packSpec: '',
      stockStatus: StockStatus.inStock,
    );
    expect(specRows(item), [('Type', 'Livestock')]);
    // Plants are stored as livestock too, so the category name wins.
    expect(specRows(item, category: 'Aquatic Plants'), [
      ('Category', 'Aquatic Plants'),
    ]);
  });
}
