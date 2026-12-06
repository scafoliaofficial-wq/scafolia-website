import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:goldfish_aquarium/features/admin/orders/create_order_page.dart';
import 'package:goldfish_aquarium/features/admin/orders/order_models.dart';
import 'package:goldfish_aquarium/features/admin/orders/orders_repository.dart';
import 'package:material_ui/material_ui.dart';

Map<String, dynamic> itemRow(
  String id,
  String name, {
  num? price,
  int stock = 5,
  List<Map<String, dynamic>>? variants,
}) => {
  'id': id,
  'name': name,
  'base_price': price,
  'stock_quantity': stock,
  'catalog_variants': variants ?? [],
};

final catalogRows = [
  itemRow(
    'i1',
    'Oranda Goldfish',
    variants: [
      {'id': 'v1', 'label': '2 in', 'price': 150, 'stock_quantity': 4},
      {'id': 'v2', 'label': '4 in', 'price': null, 'stock_quantity': 0},
    ],
  ),
  itemRow('i2', 'Fish Food', price: 99.5, stock: 10),
];

class Fake {
  final calls = <Map<String, dynamic>>[];
  Object? fail;
  OrdersRepository get repo => OrdersRepository(
    fetchCatalog: () async => catalogRows,
    callCreate: (p) async {
      if (fail != null) throw fail!;
      calls.add(p);
      return 'o1';
    },
  );
}

Future<void> pump(
  WidgetTester tester,
  Fake f, {
  OrderDraft initial = const OrderDraft(),
}) async {
  await tester.binding.setSurfaceSize(const Size(1000, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final router = GoRouter(
    initialLocation: '/admin/orders/new',
    routes: [
      GoRoute(
        path: '/admin/orders',
        builder: (c, s) => const Scaffold(body: Text('ORDERS LIST')),
        routes: [
          GoRoute(
            path: 'new',
            builder: (c, s) =>
                Scaffold(body: CreateOrderPage(initial: initial)),
          ),
          GoRoute(
            path: ':id',
            builder: (c, s) =>
                Scaffold(body: Text('ORDER ${s.pathParameters['id']}')),
          ),
        ],
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [ordersRepositoryProvider.overrideWithValue(f.repo)],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> addLine(
  WidgetTester tester,
  String itemName, {
  String? variant,
  String qty = '1',
  String? price,
}) async {
  await tester.tap(find.byKey(const Key('add-line')));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const Key('line-item')), itemName);
  await tester.pumpAndSettle();
  await tester.tap(find.text(itemName).last);
  await tester.pumpAndSettle();
  if (variant != null) {
    await tester.tap(find.byKey(const Key('line-variant')));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining(variant).last);
    await tester.pumpAndSettle();
  }
  await tester.enterText(find.byKey(const Key('line-qty')), qty);
  if (price != null) {
    await tester.enterText(find.byKey(const Key('line-price')), price);
  }
  await tester.tap(find.byKey(const Key('line-confirm')));
  await tester.pumpAndSettle();
}

Future<void> fillCustomer(WidgetTester tester) async {
  await tester.enterText(find.byKey(const Key('order-name')), '  Asha Rao ');
  await tester.enterText(
    find.byKey(const Key('order-phone')),
    '+91 98765 43210',
  );
}

void main() {
  group('models', () {
    test('validateQty', () {
      expect(validateQty('3'), isNull);
      expect(validateQty('0'), isNotNull);
      expect(validateQty('x'), isNotNull);
      expect(validateQty('10000'), isNotNull);
    });
    test('validateUnitPrice allows zero, rejects negatives and text', () {
      expect(validateUnitPrice('0'), isNull);
      expect(validateUnitPrice('12.5'), isNull);
      expect(validateUnitPrice('-1'), isNotNull);
      expect(validateUnitPrice(''), isNotNull);
    });
    test('draft total and validation', () {
      const l = OrderLine(
        itemId: 'i',
        name: 'n',
        qty: 3,
        unitPrice: 10.5,
        stock: 1,
      );
      expect(const OrderDraft(lines: [l]).total, 31.5);
      expect(l.exceedsStock, isTrue);
      expect(
        const OrderDraft(customerName: 'A', phone: '9876543210').validate(),
        'Add at least one item.',
      );
      expect(
        const OrderDraft(
          customerName: 'A',
          phone: 'abc',
          lines: [l],
        ).validate(),
        isNotNull,
      );
      expect(
        const OrderDraft(
          customerName: 'A',
          phone: '9876543210',
          lines: [l],
        ).validate(),
        isNull,
      );
    });
  });

  group('repository', () {
    const l = OrderLine(itemId: 'i', name: 'n', qty: 1, unitPrice: 1, stock: 1);
    OrdersRepository repoThrowing(Object e) =>
        OrdersRepository(callCreate: (_) async => throw e);

    test('invalid drafts never reach the server', () {
      var called = false;
      final r = OrdersRepository(
        callCreate: (_) async {
          called = true;
          return 'x';
        },
      );
      expect(
        () => r.create(const OrderDraft()),
        throwsA(isA<OrderException>()),
      );
      expect(called, isFalse);
    });
    test('maps server errors', () {
      const d = OrderDraft(customerName: 'A', phone: '9876543210', lines: [l]);
      expect(
        () => repoThrowing(Exception('Not authorized')).create(d),
        throwsA(
          predicate(
            (e) => e is OrderException && e.message.contains('not allowed'),
          ),
        ),
      );
      expect(
        () =>
            repoThrowing(Exception('Choose a variant for this item')).create(d),
        throwsA(
          predicate(
            (e) => e is OrderException && e.message.contains('variant'),
          ),
        ),
      );
      expect(
        () => repoThrowing(Exception('SocketException')).create(d),
        throwsA(
          predicate(
            (e) => e is OrderException && e.message.contains('connection'),
          ),
        ),
      );
    });
  });

  testWidgets('empty form shows validation and does not call the server', (
    tester,
  ) async {
    final f = Fake();
    await pump(tester, f);
    await tester.tap(find.byKey(const Key('order-save')));
    await tester.pumpAndSettle();
    expect(find.text('Please enter the customer name'), findsOneWidget);
    expect(f.calls, isEmpty);
  });

  testWidgets('no items yields a clear error', (tester) async {
    final f = Fake();
    await pump(tester, f);
    await fillCustomer(tester);
    await tester.tap(find.byKey(const Key('order-save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('order-error')), findsOneWidget);
    expect(find.text('Add at least one item.'), findsOneWidget);
    expect(f.calls, isEmpty);
  });

  testWidgets('item without variants prefills its price; total updates', (
    tester,
  ) async {
    await pump(tester, Fake());
    await tester.tap(find.byKey(const Key('add-line')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('line-item')), 'Fish');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fish Food').last);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, '99.50'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('line-qty')), '2');
    await tester.tap(find.byKey(const Key('line-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Total: ₹199'), findsOneWidget);
  });

  testWidgets(
    'item with variants needs a variant; picking one prefills its price',
    (tester) async {
      await pump(tester, Fake());
      await tester.tap(find.byKey(const Key('add-line')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('line-item')), 'Oranda');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Oranda Goldfish').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('line-price')), '100');
      await tester.tap(find.byKey(const Key('line-confirm')));
      await tester.pumpAndSettle();
      expect(find.text('Choose a variant'), findsOneWidget);
      await tester.tap(find.byKey(const Key('line-variant')));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('2 in').last);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextFormField, '150'), findsOneWidget);
    },
  );

  testWidgets('no item chosen is refused', (tester) async {
    await pump(tester, Fake());
    await tester.tap(find.byKey(const Key('add-line')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('line-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Choose an item'), findsOneWidget);
  });

  testWidgets('adding the same product twice merges the quantity', (
    tester,
  ) async {
    await pump(tester, Fake());
    await addLine(tester, 'Fish Food', qty: '2');
    await addLine(tester, 'Fish Food', qty: '3');
    expect(find.byKey(const Key('line-0')), findsOneWidget);
    expect(find.byKey(const Key('line-1')), findsNothing);
    expect(find.textContaining('5 × '), findsOneWidget);
  });

  testWidgets('more than stock shows a warning but is allowed', (tester) async {
    await pump(tester, Fake());
    await addLine(tester, 'Fish Food', qty: '11');
    expect(find.textContaining('Only 10 in stock'), findsOneWidget);
  });

  testWidgets('a line can be removed', (tester) async {
    await pump(tester, Fake());
    await addLine(tester, 'Fish Food');
    await tester.tap(find.byTooltip('Remove Fish Food'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('no-lines')), findsOneWidget);
  });

  testWidgets('saving sends trimmed customer, lines and opens the new order', (
    tester,
  ) async {
    final f = Fake();
    await pump(tester, f, initial: const OrderDraft(inquiryId: 'lead1'));
    await fillCustomer(tester);
    await addLine(
      tester,
      'Oranda Goldfish',
      variant: '2 in',
      qty: '2',
      price: '140',
    );
    await addLine(tester, 'Fish Food', qty: '1');
    await tester.tap(find.byKey(const Key('order-save')));
    await tester.pumpAndSettle();
    final p = f.calls.single;
    expect(p['p_customer_name'], 'Asha Rao');
    expect(p['p_phone'], '+91 98765 43210');
    expect(p['p_inquiry_id'], 'lead1');
    expect(p['p_items'], [
      {'item_id': 'i1', 'variant_id': 'v1', 'qty': 2, 'unit_price': 140.0},
      {'item_id': 'i2', 'qty': 1, 'unit_price': 99.5},
    ]);
    expect(find.text('ORDER o1'), findsOneWidget);
  });

  testWidgets('a server error is shown and the form is kept', (tester) async {
    final f = Fake()..fail = Exception('boom');
    await pump(tester, f);
    await fillCustomer(tester);
    await addLine(tester, 'Fish Food');
    await tester.tap(find.byKey(const Key('order-save')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not create the order'), findsOneWidget);
    expect(find.byKey(const Key('line-0')), findsOneWidget);
    expect(find.text('ORDERS LIST'), findsNothing);
  });

  testWidgets('prefilled values from a lead appear', (tester) async {
    await pump(
      tester,
      Fake(),
      initial: const OrderDraft(
        customerName: 'Asha',
        phone: '9876543210',
        notes: 'Quote #3',
      ),
    );
    expect(find.widgetWithText(TextFormField, 'Asha'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Quote #3'), findsOneWidget);
  });
}
