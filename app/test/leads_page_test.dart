import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/admin/leads/lead.dart';
import 'package:goldfish_aquarium/features/admin/leads/leads_page.dart';
import 'package:goldfish_aquarium/features/admin/leads/leads_repository.dart';
import 'package:material_ui/material_ui.dart';

Map<String, dynamic> row(
  String id,
  String name, {
  String status = 'new',
  bool read = false,
  String source = 'inquiry',
  String? message,
  String at = '2026-03-04T10:00:00Z',
}) => {
  'id': id,
  'name': name,
  'phone': '+91 98765 43210',
  'email': null,
  'service_category': 'General',
  'message': message,
  'preferred_slot': null,
  'source': source,
  'status': status,
  'is_read': read,
  'created_at': at,
};

Future<void> pump(
  WidgetTester tester,
  Future<List<Map<String, dynamic>>> Function() rows,
) async {
  await tester.binding.setSurfaceSize(const Size(1500, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        leadsRepositoryProvider.overrideWithValue(
          LeadsRepository((_) async => rows()),
        ),
      ],
      child: const MaterialApp(home: Scaffold(body: LeadsPage())),
    ),
  );
  await tester.pumpAndSettle();
}

double y(WidgetTester t, String text) => t.getTopLeft(find.text(text)).dy;

void main() {
  group('Lead.fromJson', () {
    test('maps fields and treats unread as not read', () {
      final l = Lead.fromJson(
        row('1', 'Asha', status: 'quoted', source: 'callback', message: 'Hi'),
      );
      expect(l.status, LeadStatus.quoted);
      expect(l.source, LeadSource.callback);
      expect(l.isUnread, isTrue);
      expect(l.message, 'Hi');
    });
    test('unknown status or source fall back instead of crashing', () {
      final l = Lead.fromJson(row('1', 'X', status: 'weird', source: 'weird'));
      expect(l.status, LeadStatus.newLead);
      expect(l.source, LeadSource.inquiry);
    });
    test('read leads are not unread', () {
      expect(Lead.fromJson(row('1', 'X', read: true)).isUnread, isFalse);
    });
  });

  final rows = [
    row('a', 'Asha', at: '2026-03-01T10:00:00Z'),
    row(
      'b',
      'Ravi',
      status: 'contacted',
      read: true,
      at: '2026-03-03T10:00:00Z',
    ),
    row(
      'c',
      'Meena',
      status: 'quoted',
      read: true,
      source: 'order',
      message: 'Cart order',
      at: '2026-03-02T10:00:00Z',
    ),
    row('d', 'Kabir', status: 'new', read: true, at: '2026-03-04T10:00:00Z'),
  ];

  testWidgets('newest first by default', (tester) async {
    await pump(tester, () async => rows);
    expect(y(tester, 'Kabir'), lessThan(y(tester, 'Ravi')));
    expect(y(tester, 'Ravi'), lessThan(y(tester, 'Meena')));
    expect(y(tester, 'Meena'), lessThan(y(tester, 'Asha')));
  });

  testWidgets('unread leads get a dot and bold name; read ones do not', (
    tester,
  ) async {
    await pump(tester, () async => rows);
    expect(find.byKey(const Key('unread-a')), findsOneWidget);
    expect(find.byKey(const Key('unread-b')), findsNothing);
    expect(
      tester.widget<Text>(find.text('Asha')).style?.fontWeight,
      FontWeight.bold,
    );
    expect(tester.widget<Text>(find.text('Ravi')).style?.fontWeight, isNull);
  });

  testWidgets('shows source, message and status', (tester) async {
    await pump(tester, () async => rows);
    expect(
      find.text('Cart order'),
      findsNWidgets(2),
    ); // source column and message
    expect(find.text('Quoted'), findsWidgets);
    expect(find.text('Contacted'), findsWidgets);
  });

  testWidgets('status chips show counts and filter', (tester) async {
    await pump(tester, () async => rows);
    expect(find.text('All (4)'), findsOneWidget);
    expect(find.text('New (2)'), findsOneWidget);
    expect(find.text('Contacted (1)'), findsOneWidget);
    expect(find.text('Quoted (1)'), findsOneWidget);
    expect(find.text('Completed (0)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('status-quoted')));
    await tester.pumpAndSettle();
    expect(find.text('Meena'), findsOneWidget);
    expect(find.text('Asha'), findsNothing);

    await tester.tap(find.byKey(const Key('status-all')));
    await tester.pumpAndSettle();
    expect(find.text('Asha'), findsOneWidget);
  });

  testWidgets('Unread only combines with the status filter', (tester) async {
    await pump(tester, () async => rows);
    expect(find.text('Unread only (1)'), findsOneWidget);
    await tester.tap(find.byKey(const Key('unread-only')));
    await tester.pumpAndSettle();
    expect(find.text('Asha'), findsOneWidget);
    expect(find.text('Kabir'), findsNothing);

    // Unread AND Contacted: nobody.
    await tester.tap(find.byKey(const Key('status-contacted')));
    await tester.pumpAndSettle();
    expect(find.text('No leads match these filters.'), findsOneWidget);
  });

  testWidgets('empty inbox message', (tester) async {
    await pump(tester, () async => []);
    expect(find.textContaining('No leads yet'), findsOneWidget);
  });

  testWidgets('error shows retry and recovers', (tester) async {
    var fail = true;
    await pump(tester, () async {
      if (fail) throw Exception('offline');
      return rows;
    });
    expect(find.text('Could not load the data.'), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Asha'), findsOneWidget);
  });
}
