import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:goldfish_aquarium/features/admin/orders/order_detail.dart';
import 'package:goldfish_aquarium/features/cart/url_opener.dart';
import 'package:goldfish_aquarium/features/admin/orders/order_detail_page.dart';
import 'package:goldfish_aquarium/features/admin/orders/orders_repository.dart';
import 'package:material_ui/material_ui.dart';

Map<String, dynamic> line(
  String item,
  int qty, {
  String? variant,
  int itemStock = 10,
  int variantStock = 2,
  double price = 100,
}) => {
  'id': 'x$item${variant ?? ''}',
  'item_id': item,
  'variant_id': variant,
  'qty': qty,
  'unit_price': price,
  'catalog_items': {'name': 'Item $item', 'stock_quantity': itemStock},
  'catalog_variants': variant == null
      ? null
      : {'label': 'Var $variant', 'stock_quantity': variantStock},
};

Map<String, dynamic> orderRow({
  String status = 'draft',
  List<Map<String, dynamic>>? lines,
}) => {
  'id': 'o1',
  'customer_name': 'Asha Rao',
  'phone': '+91 98765 43210',
  'status': status,
  'total': 300,
  'notes': 'Deliver Friday',
  'inquiry_id': null,
  'created_at': '2026-03-04T10:00:00Z',
  'fulfilled_at': status == 'fulfilled' ? '2026-03-05T10:00:00Z' : null,
  'order_items': lines ?? [line('a', 2), line('b', 1, variant: 'v')],
};

class Fake {
  Fake(this.row);
  Map<String, dynamic>? row;
  Object? confirmError;
  int confirms = 0;
  Map<String, dynamic>? afterError;
  Map<String, dynamic> receiptJson = {
    'receipt_text': 'Receipt #AB12\nTotal: Rs 300',
    'whatsapp_url': 'https://wa.me/919876543210?text=Hi',
  };
  bool failReceipt = false;
  final opened = <Uri>[];
  int receiptCalls = 0; // row served after a failed confirm

  OrdersRepository get repo => OrdersRepository(
    fetchOrder: (_) async => row,
    fetchReceipt: (_) async {
      receiptCalls++;
      if (failReceipt) throw Exception('x');
      return receiptJson;
    },
    callConfirm: (id) async {
      confirms++;
      if (confirmError != null) {
        if (afterError != null) row = afterError;
        throw confirmError!;
      }
      row = {
        ...?row,
        'status': 'fulfilled',
        'fulfilled_at': '2026-03-05T10:00:00Z',
      };
    },
  );
}

Future<void> pump(WidgetTester tester, Fake f) async {
  await tester.binding.setSurfaceSize(const Size(1000, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final router = GoRouter(
    initialLocation: '/admin/orders/o1',
    routes: [
      GoRoute(
        path: '/admin/orders',
        builder: (c, s) => const Scaffold(body: Text('ORDERS LIST')),
        routes: [
          GoRoute(
            path: ':id',
            builder: (c, s) => Scaffold(
              body: OrderDetailPage(orderId: s.pathParameters['id']!),
            ),
          ),
        ],
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ordersRepositoryProvider.overrideWithValue(f.repo),
        urlOpenerProvider.overrideWithValue((u) async {
          f.opened.add(u);
          return true;
        }),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> confirmFlow(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('fulfil')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('fulfil-confirm')));
  await tester.pumpAndSettle();
}

void main() {
  group('OrderDetail', () {
    test('variant lines use variant stock, others item stock', () {
      final o = OrderDetail.fromJson(orderRow());
      expect(o.lines[0].stock, 10);
      expect(o.lines[1].stock, 2);
      expect(o.lines[1].title, 'Item b (Var v)');
    });
    test('no shortages when stock covers the order', () {
      expect(OrderDetail.fromJson(orderRow()).shortages, isEmpty);
    });
    test('shortage per product; duplicate lines are added together', () {
      final o = OrderDetail.fromJson(
        orderRow(
          lines: [
            line('a', 6, itemStock: 10),
            line('a', 6, itemStock: 10),
            line('b', 3, variant: 'v', variantStock: 2),
          ],
        ),
      );
      expect(o.shortages.map((s) => s.toString()), [
        'Item a: need 12, have 10',
        'Item b (Var v): need 3, have 2',
      ]);
    });
    test('only drafts can be fulfilled', () {
      expect(OrderDetail.fromJson(orderRow()).canFulfill, isTrue);
      expect(
        OrderDetail.fromJson(orderRow(status: 'fulfilled')).canFulfill,
        isFalse,
      );
    });
  });

  group('repository.confirm', () {
    OrdersRepository thrower(String m) =>
        OrdersRepository(callConfirm: (_) async => throw Exception(m));
    test('insufficient stock is flagged', () {
      expect(
        () =>
            thrower('Insufficient master inventory: 1 available, 3 requested')
                .confirm('o'),
        throwsA(predicate((e) => e is OrderException && e.insufficientStock)),
      );
    });
    test('other errors are mapped', () {
      expect(
        () => thrower('Order is already fulfilled').confirm('o'),
        throwsA(
          predicate(
            (e) =>
                e is OrderException &&
                !e.insufficientStock &&
                e.message.contains('already'),
          ),
        ),
      );
      expect(
        () => thrower('Not authorized').confirm('o'),
        throwsA(
          predicate(
            (e) => e is OrderException && e.message.contains('not allowed'),
          ),
        ),
      );
      expect(
        () => thrower('SocketException').confirm('o'),
        throwsA(
          predicate(
            (e) => e is OrderException && e.message.contains('connection'),
          ),
        ),
      );
    });
  });

  testWidgets('shows customer, notes, lines and total', (tester) async {
    await pump(tester, Fake(orderRow()));
    expect(find.text('Asha Rao'), findsOneWidget);
    expect(find.text('Deliver Friday'), findsOneWidget);
    expect(find.text('Item a'), findsOneWidget);
    expect(find.text('Item b (Var v)'), findsOneWidget);
    expect(find.text('Total: ₹300'), findsOneWidget);
    expect(find.byKey(const Key('shortage-warning')), findsNothing);
  });

  testWidgets('confirming asks first; cancelling does nothing', (tester) async {
    final f = Fake(orderRow());
    await pump(tester, f);
    await tester.tap(find.byKey(const Key('fulfil')));
    await tester.pumpAndSettle();
    expect(find.textContaining('cannot be undone'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(f.confirms, 0);
  });

  testWidgets(
    'confirming fulfils and the page shows Fulfilled without the button',
    (tester) async {
      final f = Fake(orderRow());
      await pump(tester, f);
      await confirmFlow(tester);
      expect(f.confirms, 1);
      expect(
        find.descendant(
          of: find.byKey(const Key('order-status')),
          matching: find.text('Fulfilled'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('fulfil')), findsNothing);
      expect(find.textContaining('Fulfilled:'), findsOneWidget);
    },
  );

  testWidgets('a fulfilled order has no button', (tester) async {
    await pump(tester, Fake(orderRow(status: 'fulfilled')));
    expect(find.byKey(const Key('fulfil')), findsNothing);
  });

  testWidgets(
    'insufficient stock: clear message naming the product and the numbers',
    (tester) async {
      final f = Fake(orderRow(lines: [line('a', 5, itemStock: 5)]))
        ..confirmError = Exception(
          'Insufficient master inventory: 1 available, 5 requested',
        )
        ..afterError = orderRow(lines: [line('a', 5, itemStock: 1)]);
      await pump(tester, f);
      await confirmFlow(tester);
      expect(
        find.text('Not enough stock to fulfil this order.'),
        findsOneWidget,
      );
      expect(find.text('• Item a: need 5, have 1'), findsOneWidget);
      expect(find.textContaining('In stock: 1'), findsOneWidget);
      // The order stays a draft and can be retried.
      expect(find.byKey(const Key('fulfil')), findsOneWidget);
    },
  );

  testWidgets('a network error is shown and the order stays a draft', (
    tester,
  ) async {
    final f = Fake(orderRow())..confirmError = Exception('SocketException');
    await pump(tester, f);
    await confirmFlow(tester);
    expect(find.textContaining('Check your connection'), findsOneWidget);
    expect(find.byKey(const Key('fulfil')), findsOneWidget);
  });

  testWidgets(
    'already fulfilled elsewhere: message, then the page shows the real state',
    (tester) async {
      final f = Fake(orderRow())
        ..confirmError = Exception('Order is already fulfilled')
        ..afterError = orderRow(status: 'fulfilled');
      await pump(tester, f);
      await confirmFlow(tester);
      expect(find.byKey(const Key('fulfil')), findsNothing);
    },
  );

  testWidgets('unknown order offers a way back', (tester) async {
    await pump(tester, Fake(null));
    expect(find.text('This order no longer exists.'), findsOneWidget);
    await tester.tap(find.text('Back to orders'));
    await tester.pumpAndSettle();
    expect(find.text('ORDERS LIST'), findsOneWidget);
  });

  group('receipt', () {
    test('Receipt parses; only wa.me https links are accepted', () {
      final r = Receipt.fromJson({
        'receipt_text': 'x',
        'whatsapp_url': 'https://wa.me/1?text=a',
      });
      expect(r.whatsappUri, isNotNull);
      expect(
        Receipt.fromJson({
          'receipt_text': 'x',
          'whatsapp_url': 'https://evil.test/',
        }).whatsappUri,
        isNull,
      );
      expect(
        Receipt.fromJson({
          'receipt_text': 'x',
          'whatsapp_url': 'javascript:alert(1)',
        }).whatsappUri,
        isNull,
      );
      expect(Receipt.fromJson({'receipt_text': 'x'}).whatsappUri, isNull);
      expect(
        () => Receipt.fromJson({'receipt_text': ' '}),
        throwsFormatException,
      );
    });

    testWidgets('a draft shows no receipt and does not ask for one', (
      tester,
    ) async {
      final f = Fake(orderRow());
      await pump(tester, f);
      expect(find.byKey(const Key('receipt-text')), findsNothing);
      expect(f.receiptCalls, 0);
    });

    testWidgets('after fulfilling, the receipt appears and WhatsApp opens', (
      tester,
    ) async {
      final f = Fake(orderRow());
      await pump(tester, f);
      await confirmFlow(tester);
      expect(find.byKey(const Key('receipt-text')), findsOneWidget);
      expect(find.textContaining('Receipt #AB12'), findsOneWidget);
      await tester.tap(find.byKey(const Key('receipt-whatsapp')));
      await tester.pumpAndSettle();
      expect(f.opened.single.host, 'wa.me');
    });

    testWidgets('an already fulfilled order shows its receipt on load', (
      tester,
    ) async {
      await pump(tester, Fake(orderRow(status: 'fulfilled')));
      expect(find.byKey(const Key('receipt-text')), findsOneWidget);
    });

    testWidgets('copy puts the receipt text on the clipboard', (tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await pump(tester, Fake(orderRow(status: 'fulfilled')));
      await tester.tap(find.byKey(const Key('receipt-copy')));
      await tester.pumpAndSettle();
      expect(copied, contains('Receipt #AB12'));
    });

    testWidgets('an unusable phone disables WhatsApp and says why', (
      tester,
    ) async {
      final f = Fake(orderRow(status: 'fulfilled'))
        ..receiptJson = {'receipt_text': 'R', 'whatsapp_url': 'nonsense'};
      await pump(tester, f);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('receipt-whatsapp')))
            .onPressed,
        isNull,
      );
      expect(find.byKey(const Key('receipt-no-whatsapp')), findsOneWidget);
    });

    testWidgets('a receipt failure keeps the order and offers retry', (
      tester,
    ) async {
      final f = Fake(orderRow(status: 'fulfilled'))..failReceipt = true;
      await pump(tester, f);
      expect(find.text('Could not load the receipt.'), findsOneWidget);
      expect(find.text('Asha Rao'), findsOneWidget);
      f.failReceipt = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('receipt-text')), findsOneWidget);
    });
  });
}
