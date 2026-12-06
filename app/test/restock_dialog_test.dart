import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/admin/inventory/admin_inventory_repository.dart';
import 'package:goldfish_aquarium/features/admin/inventory/inventory_page.dart';
import 'package:goldfish_aquarium/features/admin/inventory/item_draft.dart';
import 'package:material_ui/material_ui.dart';

class Calls {
  final restocks = <({String itemId, String? variantId, int qty})>[];
  Object? fail;
  var items = [
    {
      'id': 'i1',
      'name': 'Oranda',
      'slug': 'oranda',
      'kind': 'livestock',
      'stock_quantity': 4,
      'low_stock_threshold': 3,
      'is_published': true,
      'price_on_request': false,
      'base_price': 10,
      'catalog_variants': [],
    },
  ];
  var variants = <Map<String, dynamic>>[];
}

AdminInventoryRepository repoFor(Calls c) => AdminInventoryRepository(
  () async => c.items,
  fetchVariants: (_) async => c.variants,
  callRestock: ({required itemId, variantId, required qty}) async {
    if (c.fail != null) throw c.fail!;
    c.restocks.add((itemId: itemId, variantId: variantId, qty: qty));
  },
);

Future<void> pump(WidgetTester tester, Calls c) async {
  await tester.binding.setSurfaceSize(const Size(1200, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        adminInventoryRepositoryProvider.overrideWithValue(repoFor(c)),
      ],
      child: const MaterialApp(home: Scaffold(body: InventoryPage())),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> openDialog(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('restock-i1')));
  await tester.pumpAndSettle();
}

Future<void> submit(WidgetTester tester, String qty) async {
  await tester.enterText(find.byKey(const Key('restock-qty')), qty);
  await tester.tap(find.widgetWithText(FilledButton, 'Add stock'));
  await tester.pumpAndSettle();
}

void main() {
  test('validateRestockQty', () {
    expect(validateRestockQty('1'), isNull);
    expect(validateRestockQty(' 25 '), isNull);
    expect(validateRestockQty('1000000'), isNull);
    for (final bad in [null, '', '0', '-3', '1.5', 'x', '1000001']) {
      expect(validateRestockQty(bad), isNotNull, reason: '$bad');
    }
  });

  group('repository.restock', () {
    test('passes ids and quantity to the database function', () async {
      final c = Calls();
      await repoFor(c).restock('i1', variantId: 'v1', qty: 5);
      await repoFor(c).restock('i1', qty: 2);
      expect(c.restocks.map((r) => (r.itemId, r.variantId, r.qty)), [
        ('i1', 'v1', 5),
        ('i1', null, 2),
      ]);
    });

    test('a bad quantity never reaches the database', () async {
      final c = Calls();
      await expectLater(
        repoFor(c).restock('i1', qty: 0),
        throwsA(isA<ItemSaveException>()),
      );
      expect(c.restocks, isEmpty);
    });

    test('database errors become friendly messages', () async {
      final c = Calls()..fail = Exception('Not authorized');
      await expectLater(
        repoFor(c).restock('i1', qty: 1),
        throwsA(
          isA<ItemSaveException>().having(
            (e) => e.message,
            'm',
            contains('permission'),
          ),
        ),
      );
      c.fail = Exception('Item or variant not found');
      await expectLater(
        repoFor(c).restock('i1', qty: 1),
        throwsA(
          isA<ItemSaveException>().having(
            (e) => e.message,
            'm',
            contains('no longer exists'),
          ),
        ),
      );
      c.fail = Exception('socket');
      await expectLater(
        repoFor(c).restock('i1', qty: 1),
        throwsA(
          isA<ItemSaveException>().having(
            (e) => e.message,
            'm',
            contains('connection'),
          ),
        ),
      );
    });
  });

  testWidgets('restocks the item itself and confirms', (tester) async {
    final c = Calls();
    await pump(tester, c);
    await openDialog(tester);
    expect(find.text('Restock Oranda'), findsOneWidget);
    expect(find.text('Oranda (4 in stock)'), findsOneWidget);
    await submit(tester, '12');
    expect(c.restocks.single.qty, 12);
    expect(c.restocks.single.variantId, isNull);
    expect(find.text('Restock Oranda'), findsNothing);
    expect(find.text('Stock added to Oranda.'), findsOneWidget);
  });

  testWidgets('an item with variants lets you pick which one arrived', (
    tester,
  ) async {
    final c = Calls()
      ..items = [
        {
          ...Calls().items.first,
          'catalog_variants': [
            {'stock_quantity': 2},
          ],
        },
      ]
      ..variants = [
        {
          'id': 'v1',
          'item_id': 'i1',
          'label': '2 in',
          'stock_quantity': 2,
          'sort_order': 0,
        },
      ];
    await pump(tester, c);
    await openDialog(tester);
    await tester.tap(find.byKey(const Key('restock-target')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2 in (2 in stock)').last);
    await tester.pumpAndSettle();
    await submit(tester, '3');
    expect(c.restocks.single.variantId, 'v1');
    expect(c.restocks.single.qty, 3);
  });

  testWidgets('invalid quantity shows an error and sends nothing', (
    tester,
  ) async {
    final c = Calls();
    await pump(tester, c);
    await openDialog(tester);
    await submit(tester, '0');
    expect(find.text('Enter at least 1'), findsOneWidget);
    expect(c.restocks, isEmpty);
    await submit(tester, '');
    expect(find.text('Enter how many units arrived'), findsOneWidget);
  });

  testWidgets('a failed restock keeps the dialog open with a message', (
    tester,
  ) async {
    final c = Calls()..fail = Exception('socket');
    await pump(tester, c);
    await openDialog(tester);
    await submit(tester, '5');
    expect(find.textContaining('Could not restock'), findsOneWidget);
    expect(find.text('Restock Oranda'), findsOneWidget);
  });

  testWidgets('Cancel closes without restocking', (tester) async {
    final c = Calls();
    await pump(tester, c);
    await openDialog(tester);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Restock Oranda'), findsNothing);
    expect(c.restocks, isEmpty);
  });
}
