import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:goldfish_aquarium/features/admin/orders/order_detail.dart';
import 'package:goldfish_aquarium/features/admin/orders/orders_page.dart';
import 'package:goldfish_aquarium/features/admin/orders/orders_repository.dart';
import 'package:material_ui/material_ui.dart';

Map<String, dynamic> o(
  String id,
  String name,
  String status,
  num total,
  String at,
) => {
  'id': id,
  'customer_name': name,
  'phone': '9876543210',
  'status': status,
  'total': total,
  'created_at': at,
};

final rows = [
  o('a', 'Asha', 'draft', 1500, '2026-03-04T10:00:00Z'),
  o('b', 'Bala', 'fulfilled', 250.5, '2026-03-06T10:00:00Z'),
  o('c', 'Chitra', 'cancelled', 0, '2026-03-05T10:00:00Z'),
];

Future<void> pump(
  WidgetTester tester, {
  List<Map<String, dynamic>>? data,
  bool fail = false,
}) async {
  await tester.binding.setSurfaceSize(const Size(1400, 1000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final router = GoRouter(
    initialLocation: '/admin/orders',
    routes: [
      GoRoute(
        path: '/admin/orders',
        builder: (c, s) => const Scaffold(body: OrdersPage()),
        routes: [
          GoRoute(path: 'new', builder: (c, s) => const Text('NEW ORDER')),
          GoRoute(
            path: ':id',
            builder: (c, s) => Text('ORDER ${s.pathParameters['id']}'),
          ),
        ],
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ordersRepositoryProvider.overrideWithValue(
          OrdersRepository(
            fetchOrders: (_) async {
              if (fail) throw Exception('x');
              return data ?? rows;
            },
          ),
        ),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('OrderSummary parses and unknown status falls back to draft', () {
    final s = OrderSummary.fromJson(
      o('a', 'A', 'weird', 12, '2026-03-04T10:00:00Z'),
    );
    expect(s.status, OrderStatus.draft);
    expect(s.total, 12);
  });

  testWidgets('lists orders newest first with status and total', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('Asha'), findsOneWidget);
    expect(find.text('₹1,500'), findsOneWidget);
    expect(find.text('₹250.50'), findsOneWidget);
    expect(find.byKey(const Key('status-b')), findsOneWidget);
    double y(String n) => tester.getTopLeft(find.text(n)).dy;
    expect(y('Bala'), lessThan(y('Chitra')));
    expect(y('Chitra'), lessThan(y('Asha')));
  });

  testWidgets('status chips show counts and filter', (tester) async {
    await pump(tester);
    expect(find.text('All (3)'), findsOneWidget);
    expect(find.text('Draft (1)'), findsOneWidget);
    await tester.tap(find.byKey(const Key('status-draft')));
    await tester.pumpAndSettle();
    expect(find.text('Asha'), findsOneWidget);
    expect(find.text('Bala'), findsNothing);
  });

  testWidgets('empty state invites creating an order', (tester) async {
    await pump(tester, data: []);
    expect(find.textContaining('No orders yet'), findsOneWidget);
  });

  testWidgets('a load failure shows retry', (tester) async {
    await pump(tester, fail: true);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('New order and row taps navigate', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key('new-order')));
    await tester.pumpAndSettle();
    expect(find.text('NEW ORDER'), findsOneWidget);
    // back
    await pump(tester);
    await tester.tap(find.text('Asha'));
    await tester.pumpAndSettle();
    expect(find.text('ORDER a'), findsOneWidget);
  });
}
