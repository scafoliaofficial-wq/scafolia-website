import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:goldfish_aquarium/features/admin/leads/lead.dart';
import 'package:goldfish_aquarium/features/admin/leads/lead_detail_page.dart';
import 'package:goldfish_aquarium/features/admin/leads/leads_repository.dart';
import 'package:goldfish_aquarium/features/admin/orders/lead_order.dart';
import 'package:goldfish_aquarium/features/admin/orders/order_models.dart';
import 'package:goldfish_aquarium/features/admin/orders/orders_repository.dart';
import 'package:material_ui/material_ui.dart';

Map<String, dynamic> row({
  String? message = 'Need a 4ft tank',
  String service = 'Custom Aquarium Build',
  String name = 'Asha  Rao',
}) => {
  'id': 'l 1&x',
  'name': name,
  'phone': ' +91 98765 43210 ',
  'service_category': service,
  'message': message,
  'source': 'callback',
  'status': 'new',
  'is_read': true,
  'created_at': '2026-03-04T10:00:00Z',
};

Future<GoRouter> pump(
  WidgetTester tester, {
  Map<String, dynamic>? lead,
  bool failLoad = false,
  String start = '/admin/leads/l',
}) async {
  await tester.binding.setSurfaceSize(const Size(1000, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final router = GoRouter(
    initialLocation: start,
    routes: [
      GoRoute(
        path: '/admin/leads/:id',
        builder: (c, s) =>
            Scaffold(body: LeadDetailPage(leadId: s.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/admin/orders',
        builder: (c, s) => const Scaffold(body: Text('ORDERS LIST')),
        routes: [
          GoRoute(
            path: 'new',
            builder: (c, s) => Scaffold(
              body: NewOrderPage(leadId: s.uri.queryParameters['lead']),
            ),
          ),
        ],
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        leadsRepositoryProvider.overrideWithValue(
          LeadsRepository(
            (_) async => [],
            fetchOne: (_) async {
              if (failLoad) throw Exception('x');
              return lead;
            },
            fetchEvents: (_) async => [],
            setRead: (_) async {},
          ),
        ),
        ordersRepositoryProvider.overrideWithValue(
          OrdersRepository(fetchCatalog: () async => []),
        ),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  group('draftFromLead', () {
    test('copies contact details, links the lead, builds notes', () {
      final d = draftFromLead(Lead.fromJson(row()));
      expect(d.customerName, 'Asha Rao');
      expect(d.phone, '+91 98765 43210');
      expect(d.inquiryId, 'l 1&x');
      expect(d.notes, 'Requested: Custom Aquarium Build\n\nNeed a 4ft tank');
      expect(d.lines, isEmpty);
    });
    test('no message or service gives empty notes', () {
      expect(
        draftFromLead(Lead.fromJson(row(message: null, service: ''))).notes,
        '',
      );
    });
    test('very long messages are cut to the notes limit', () {
      final d = draftFromLead(Lead.fromJson(row(message: 'x' * 3000)));
      expect(d.notes.length, maxOrderNotes);
    });
    test('path encodes the lead id', () {
      expect(newOrderPathForLead('a b&c'), '/admin/orders/new?lead=a+b%26c');
    });
  });

  testWidgets('Create order on a lead opens the form prefilled', (
    tester,
  ) async {
    await pump(tester, lead: row());
    await tester.tap(find.byKey(const Key('lead-create-order')));
    await tester.pumpAndSettle();
    expect(find.text('New order'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Asha Rao'), findsOneWidget);
    expect(
      find.widgetWithText(TextFormField, '+91 98765 43210'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Requested: Custom Aquarium Build'),
      findsOneWidget,
    );
  });

  testWidgets('without a lead the form is blank', (tester) async {
    await pump(tester, start: '/admin/orders/new');
    expect(find.text('New order'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Asha Rao'), findsNothing);
  });

  testWidgets('an unknown lead offers a blank order', (tester) async {
    await pump(tester, lead: null, start: '/admin/orders/new?lead=gone');
    expect(find.text('This lead no longer exists.'), findsOneWidget);
    await tester.tap(find.text('Start a blank order'));
    await tester.pumpAndSettle();
    expect(find.text('New order'), findsOneWidget);
  });

  testWidgets('a lead load failure can be retried', (tester) async {
    await pump(
      tester,
      lead: row(),
      failLoad: true,
      start: '/admin/orders/new?lead=l',
    );
    expect(find.text('Could not load the lead.'), findsOneWidget);
  });
}
