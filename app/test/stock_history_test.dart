import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/admin/inventory/admin_inventory_repository.dart';
import 'package:goldfish_aquarium/features/admin/inventory/inventory_page.dart';
import 'package:goldfish_aquarium/features/admin/inventory/stock_movement.dart';
import 'package:material_ui/material_ui.dart';

Map<String, dynamic> mv(
  String id,
  int delta,
  String reason, {
  String? variant,
  String? order,
  String at = '2026-03-04T10:30:00Z',
}) => {
  'id': id,
  'item_id': 'i1',
  'delta': delta,
  'reason': reason,
  'created_at': at,
  'order_id': order,
  'catalog_variants': variant == null ? null : {'label': variant},
};

class Fake {
  List<Map<String, dynamic>> moves = [];
  bool fail = false;
  final requested = <(String, int)>[];
}

Future<void> pump(WidgetTester tester, Fake f) async {
  await tester.binding.setSurfaceSize(const Size(1200, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final repo = AdminInventoryRepository(
    () async => [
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
      },
    ],
    fetchMovements: (id, limit) async {
      f.requested.add((id, limit));
      if (f.fail) throw Exception('offline');
      return f.moves;
    },
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [adminInventoryRepositoryProvider.overrideWithValue(repo)],
      child: const MaterialApp(home: Scaffold(body: InventoryPage())),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> open(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('history-i1')));
  await tester.pumpAndSettle();
}

void main() {
  group('StockMovement.fromJson', () {
    test('reads sale / restock / adjust and the variant label', () {
      expect(
        StockMovement.fromJson(mv('1', -1, 'sale')).reason,
        MovementReason.sale,
      );
      expect(
        StockMovement.fromJson(mv('1', 5, 'restock', variant: '2 in'))
            .variantLabel,
        '2 in',
      );
      expect(
        StockMovement.fromJson(mv('1', 2, 'adjust')).reason,
        MovementReason.adjust,
      );
      expect(
        StockMovement.fromJson(mv('1', 2, 'something-new')).reason,
        MovementReason.adjust,
      );
    });

    test('deltaText signs the number', () {
      expect(StockMovement.fromJson(mv('1', 12, 'restock')).deltaText, '+12');
      expect(StockMovement.fromJson(mv('1', -3, 'sale')).deltaText, '-3');
    });
  });

  testWidgets(
    'opens a panel listing changes with signs, reasons, variants and orders',
    (tester) async {
      final f = Fake()
        ..moves = [
          mv('a', 12, 'restock'),
          mv('b', -1, 'sale', variant: '2 in', order: 'abcdef1234567890'),
          mv('c', -2, 'adjust'),
        ];
      await pump(tester, f);
      await open(tester);
      expect(find.text('Stock history'), findsOneWidget);
      expect(find.text('Oranda'), findsWidgets);
      expect(tester.widget<Text>(find.byKey(const Key('delta-a'))).data, '+12');
      expect(tester.widget<Text>(find.byKey(const Key('delta-b'))).data, '-1');
      expect(find.text('Restock'), findsOneWidget);
      expect(find.text('Sale · 2 in · Order abcdef12'), findsOneWidget);
      expect(find.text('Adjustment'), findsOneWidget);
      expect(f.requested.single, ('i1', 100));
    },
  );

  testWidgets('empty history message', (tester) async {
    await pump(tester, Fake());
    await open(tester);
    expect(find.text('No stock changes recorded yet.'), findsOneWidget);
  });

  testWidgets('error shows retry and recovers', (tester) async {
    final f = Fake()..fail = true;
    await pump(tester, f);
    await open(tester);
    expect(find.text('Could not load the history.'), findsOneWidget);
    f
      ..fail = false
      ..moves = [mv('a', 3, 'restock')];
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('delta-a')), findsOneWidget);
  });

  testWidgets('Close button and tapping outside both dismiss the panel', (
    tester,
  ) async {
    await pump(tester, Fake());
    await open(tester);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Stock history'), findsNothing);

    await open(tester);
    await tester.tapAt(const Offset(20, 400)); // the dimmed area on the left
    await tester.pumpAndSettle();
    expect(find.text('Stock history'), findsNothing);
  });
}
