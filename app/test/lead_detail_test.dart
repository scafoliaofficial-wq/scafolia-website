import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:goldfish_aquarium/features/admin/leads/lead.dart';
import 'package:goldfish_aquarium/features/admin/leads/lead_detail_page.dart';
import 'package:goldfish_aquarium/features/admin/leads/lead_outreach.dart';
import 'package:goldfish_aquarium/features/cart/url_opener.dart';
import 'package:goldfish_aquarium/features/admin/leads/leads_page.dart';
import 'package:goldfish_aquarium/features/admin/leads/leads_repository.dart';
import 'package:material_ui/material_ui.dart';

Map<String, dynamic> leadRow({
  bool read = false,
  String status = 'new',
  String? message = 'Need a 4ft tank',
}) => {
  'id': 'l1',
  'name': 'Asha Rao',
  'phone': '+91 98765 43210',
  'email': 'asha@example.com',
  'service_category': 'Custom Aquarium Build',
  'message': message,
  'preferred_slot': 'Morning 09:00-12:00',
  'source': 'callback',
  'status': status,
  'is_read': read,
  'created_at': '2026-03-04T10:00:00Z',
};

Map<String, dynamic> event(
  String id, {
  String? from,
  String? to,
  String? note,
  String at = '2026-03-05T10:00:00Z',
}) => {
  'id': id,
  'inquiry_id': 'l1',
  'from_status': from,
  'to_status': to,
  'note': note,
  'created_at': at,
};

class Fake {
  Fake({this.lead, this.events = const []});
  Map<String, dynamic>? lead;
  List<Map<String, dynamic>> events;
  final marked = <String>[];
  bool failMark = false;
  bool failEvents = false;
  String? failStatus; // error text to throw
  final changes = <List<String>>[];
  final opened = <Uri>[];
  bool openOk = true;

  LeadsRepository get repo => LeadsRepository(
    (_) async => lead == null ? [] : [lead!],
    fetchOne: (_) async => lead,
    fetchEvents: (_) async {
      if (failEvents) throw Exception('x');
      return events;
    },
    setRead: (id) async {
      if (failMark) throw Exception('x');
      marked.add(id);
      lead = {...?lead, 'is_read': true};
    },
    insertNote: (id, note) async {
      if (failStatus != null) throw Exception(failStatus);
      events = [...events, event('n${events.length}', note: note)];
    },
    updateNote: (id, note) async {
      if (failStatus != null) throw Exception(failStatus);
      events = [
        for (final e in events) e['id'] == id ? {...e, 'note': note} : e,
      ];
    },
    setStatus: (id, to, note) async {
      if (failStatus != null) throw Exception(failStatus);
      changes.add([id, to, note]);
      events = [
        ...events,
        event(
          'n${events.length}',
          from: lead!['status'] as String,
          to: to,
          note: note,
        ),
      ];
      lead = {...?lead, 'status': to};
    },
  );
}

Future<GoRouter> pump(
  WidgetTester tester,
  Fake f, {
  String start = '/admin/leads/l1',
}) async {
  await tester.binding.setSurfaceSize(const Size(1400, 1200));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final router = GoRouter(
    initialLocation: start,
    routes: [
      GoRoute(
        path: '/admin/leads',
        builder: (c, s) => const Scaffold(body: LeadsPage()),
        routes: [
          GoRoute(
            path: ':id',
            builder: (c, s) =>
                Scaffold(body: LeadDetailPage(leadId: s.pathParameters['id']!)),
          ),
        ],
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        leadsRepositoryProvider.overrideWithValue(f.repo),
        urlOpenerProvider.overrideWithValue((uri) async {
          f.opened.add(uri);
          return f.openOk;
        }),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  group('LeadEvent', () {
    test('status change title uses labels and an arrow', () {
      final e = LeadEvent.fromJson(event('1', from: 'new', to: 'contacted'));
      expect(e.isStatusChange, isTrue);
      expect(e.title, 'New → Contacted');
    });
    test('no previous status', () {
      expect(
        LeadEvent.fromJson(event('1', to: 'quoted')).title,
        'Status: Quoted',
      );
    });
    test('a note without a status change is just a note', () {
      final e = LeadEvent.fromJson(
        event('1', from: 'quoted', to: 'quoted', note: 'Called back'),
      );
      expect(e.isStatusChange, isFalse);
      expect(e.title, 'Note');
      expect(LeadEvent.fromJson(event('2', note: 'x')).title, 'Note');
    });
  });

  testWidgets('shows every field and the full message', (tester) async {
    await pump(tester, Fake(lead: leadRow(read: true)));
    expect(find.text('Asha Rao'), findsOneWidget);
    expect(find.text('+91 98765 43210'), findsOneWidget);
    expect(find.text('asha@example.com'), findsOneWidget);
    expect(find.text('Custom Aquarium Build'), findsOneWidget);
    expect(find.text('Morning 09:00-12:00'), findsOneWidget);
    expect(find.text('Callback'), findsOneWidget);
    expect(find.text('Need a 4ft tank'), findsOneWidget);
    expect(find.text('New'), findsOneWidget); // status chip
  });

  testWidgets('missing optional fields show a dash and no message text', (
    tester,
  ) async {
    final row = leadRow(read: true, message: null)
      ..['email'] = null
      ..['preferred_slot'] = null;
    await pump(tester, Fake(lead: row));
    expect(find.text('No message.'), findsOneWidget);
    expect(find.text('-'), findsNWidgets(2));
  });

  testWidgets(
    'timeline starts with the received entry then lists events in order',
    (tester) async {
      await pump(
        tester,
        Fake(
          lead: leadRow(read: true),
          events: [
            event(
              'e1',
              from: 'new',
              to: 'contacted',
              at: '2026-03-05T10:00:00Z',
            ),
            event(
              'e2',
              from: 'contacted',
              to: 'quoted',
              note: 'Sent quote for ₹40,000',
              at: '2026-03-06T10:00:00Z',
            ),
          ],
        ),
      );
      expect(find.byKey(const Key('event-received')), findsOneWidget);
      expect(find.text('New → Contacted'), findsOneWidget);
      expect(find.text('Contacted → Quoted'), findsOneWidget);
      expect(find.text('Sent quote for ₹40,000'), findsOneWidget);
      double y(String k) => tester.getTopLeft(find.byKey(Key(k))).dy;
      expect(y('event-received'), lessThan(y('event-e1')));
      expect(y('event-e1'), lessThan(y('event-e2')));
    },
  );

  testWidgets(
    'a timeline failure keeps the rest of the page and offers retry',
    (tester) async {
      final f = Fake(lead: leadRow(read: true))..failEvents = true;
      await pump(tester, f);
      expect(find.text('Could not load the timeline.'), findsOneWidget);
      expect(find.text('Asha Rao'), findsOneWidget);
      f.failEvents = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('event-received')), findsOneWidget);
    },
  );

  testWidgets('opening an unread lead marks it read, once', (tester) async {
    final f = Fake(lead: leadRow());
    await pump(tester, f);
    expect(f.marked, ['l1']);
  });

  testWidgets('an already-read lead is not marked again', (tester) async {
    final f = Fake(lead: leadRow(read: true));
    await pump(tester, f);
    expect(f.marked, isEmpty);
  });

  testWidgets('failing to mark as read does not break the page', (
    tester,
  ) async {
    final f = Fake(lead: leadRow())..failMark = true;
    await pump(tester, f);
    expect(find.text('Asha Rao'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unknown lead shows a not-found message with a way back', (
    tester,
  ) async {
    await pump(tester, Fake(lead: null));
    expect(find.text('This lead no longer exists.'), findsOneWidget);
    await tester.tap(find.text('Back to leads'));
    await tester.pumpAndSettle();
    expect(find.byType(LeadsPage), findsOneWidget);
  });

  testWidgets(
    'list row opens the detail; the unread dot is gone after coming back',
    (tester) async {
      final f = Fake(lead: leadRow());
      await pump(tester, f, start: '/admin/leads');
      expect(find.byKey(const Key('unread-l1')), findsOneWidget);
      await tester.tap(find.text('Asha Rao'));
      await tester.pumpAndSettle();
      expect(find.text('Timeline'), findsOneWidget);
      await tester.tap(find.byTooltip('Back to leads'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('unread-l1')), findsNothing);
    },
  );

  group('status change', () {
    test('LeadStatus.next follows the pipeline', () {
      expect(LeadStatus.newLead.next, LeadStatus.contacted);
      expect(LeadStatus.quoted.next, LeadStatus.completed);
      expect(LeadStatus.completed.next, isNull);
    });

    testWidgets('offers every other status, not the current one', (
      tester,
    ) async {
      await pump(tester, Fake(lead: leadRow(read: true, status: 'contacted')));
      expect(find.byKey(const Key('status-contacted')), findsNothing);
      expect(find.byKey(const Key('status-new')), findsOneWidget);
      expect(find.byKey(const Key('status-quoted')), findsOneWidget);
      expect(find.byKey(const Key('status-completed')), findsOneWidget);
      expect(
        tester.widget(find.byKey(const Key('status-quoted'))),
        isA<FilledButton>(),
      );
    });

    testWidgets('a completed lead has no emphasised next step', (tester) async {
      await pump(tester, Fake(lead: leadRow(read: true, status: 'completed')));
      expect(find.byType(FilledButton), findsNothing);
    });

    testWidgets('the note is required', (tester) async {
      final f = Fake(lead: leadRow(read: true));
      await pump(tester, f);
      await tester.tap(find.byKey(const Key('status-contacted')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('status-note')), '   ');
      await tester.tap(find.byKey(const Key('status-confirm')));
      await tester.pumpAndSettle();
      expect(find.text('A note is required.'), findsOneWidget);
      expect(f.changes, isEmpty);
    });

    testWidgets('cancelling changes nothing', (tester) async {
      final f = Fake(lead: leadRow(read: true));
      await pump(tester, f);
      await tester.tap(find.byKey(const Key('status-contacted')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(f.changes, isEmpty);
    });

    testWidgets('confirming updates the chip and the timeline with the note', (
      tester,
    ) async {
      final f = Fake(lead: leadRow(read: true));
      await pump(tester, f);
      await tester.tap(find.byKey(const Key('status-contacted')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('status-note')),
        '  Called, wants a visit ',
      );
      await tester.tap(find.byKey(const Key('status-confirm')));
      await tester.pumpAndSettle();
      expect(f.changes, [
        ['l1', 'contacted', 'Called, wants a visit'],
      ]);
      expect(
        find.descendant(
          of: find.byKey(const Key('lead-status')),
          matching: find.text('Contacted'),
        ),
        findsOneWidget,
      );
      expect(find.text('New → Contacted'), findsOneWidget);
      expect(find.text('Called, wants a visit'), findsOneWidget);
    });

    testWidgets('a server error is shown and the status stays', (tester) async {
      final f = Fake(lead: leadRow(read: true))..failStatus = 'Not authorized';
      await pump(tester, f);
      await tester.tap(find.byKey(const Key('status-contacted')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('status-note')), 'x');
      await tester.tap(find.byKey(const Key('status-confirm')));
      await tester.pumpAndSettle();
      expect(find.text('You are not allowed to do that.'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('lead-status')),
          matching: find.text('New'),
        ),
        findsOneWidget,
      );
    });

    test('repository maps errors and validates the note', () async {
      LeadsRepository repo(Object? err) => LeadsRepository(
        (_) async => [],
        setStatus: (a, b, c) async {
          if (err != null) throw err;
        },
      );
      expect(
        () => repo(null).changeStatus('l', LeadStatus.quoted, ' '),
        throwsA(isA<LeadStatusException>()),
      );
      expect(
        () => repo(null).changeStatus('l', LeadStatus.quoted, 'x' * 501),
        throwsA(isA<LeadStatusException>()),
      );
      expect(
        () =>
            repo(Exception('Lead is already quoted'))
                .changeStatus('l', LeadStatus.quoted, 'x'),
        throwsA(
          predicate(
            (e) => e is LeadStatusException && e.message.contains('already'),
          ),
        ),
      );
      expect(
        () =>
            repo(Exception('SocketException'))
                .changeStatus('l', LeadStatus.quoted, 'x'),
        throwsA(
          predicate(
            (e) => e is LeadStatusException && e.message.contains('connection'),
          ),
        ),
      );
    });
  });

  group('WhatsApp outreach', () {
    Lead lead({
      String phone = '+91 98765 43210',
      String status = 'new',
      String service = 'Custom Aquarium Build',
      String name = 'Asha Rao',
    }) => Lead.fromJson({
      ...leadRow(status: status),
      'phone': phone,
      'service_category': service,
      'name': name,
    });

    test('digits: country code, leading zero, bad numbers', () {
      expect(whatsAppDigits('+91 98765-43210'), '919876543210');
      expect(whatsAppDigits('98765 43210'), '919876543210');
      expect(whatsAppDigits('098765 43210'), '919876543210');
      expect(whatsAppDigits('123'), isNull);
      expect(whatsAppDigits('1' * 16), isNull);
    });

    test('message depends on status and uses the first name only', () {
      expect(outreachMessage(lead()), contains('Hello Asha,'));
      expect(
        outreachMessage(lead()),
        contains('enquiry about Custom Aquarium Build'),
      );
      expect(outreachMessage(lead(status: 'quoted')), contains('quote'));
      expect(
        outreachMessage(lead(status: 'completed')),
        contains('Thank you for choosing us'),
      );
      expect(outreachMessage(lead(name: '  ')), contains('Hello there,'));
    });

    test('a newline in the name cannot add lines', () {
      expect(outreachMessage(lead(name: 'Bob\nEvil')).contains('\n'), isFalse);
    });

    test('url is wa.me with the encoded text; null for a bad phone', () {
      final u = outreachUrl(lead())!;
      expect(u, startsWith('https://wa.me/919876543210?text='));
      expect(Uri.parse(u).queryParameters['text'], outreachMessage(lead()));
      expect(outreachUrl(lead(phone: 'abc')), isNull);
    });

    testWidgets('button opens the link', (tester) async {
      final f = Fake(lead: leadRow(read: true));
      await pump(tester, f);
      await tester.tap(find.byKey(const Key('lead-whatsapp')));
      await tester.pumpAndSettle();
      expect(
        f.opened.single.toString(),
        startsWith('https://wa.me/919876543210'),
      );
    });

    testWidgets('failure to open is reported', (tester) async {
      final f = Fake(lead: leadRow(read: true))..openOk = false;
      await pump(tester, f);
      await tester.tap(find.byKey(const Key('lead-whatsapp')));
      await tester.pumpAndSettle();
      expect(find.text('Could not open WhatsApp.'), findsOneWidget);
    });

    testWidgets('unusable phone disables the button', (tester) async {
      final f = Fake(lead: {...leadRow(read: true), 'phone': 'abc'});
      await pump(tester, f);
      expect(
        tester
            .widget<OutlinedButton>(find.byKey(const Key('lead-whatsapp')))
            .onPressed,
        isNull,
      );
    });
  });

  group('operator notes', () {
    test('isNote only for entries with no status', () {
      expect(LeadEvent.fromJson(event('1', note: 'x')).isNote, isTrue);
      expect(
        LeadEvent.fromJson(event('1', from: 'new', to: 'contacted')).isNote,
        isFalse,
      );
    });

    testWidgets('add a note: trimmed, shown in the timeline', (tester) async {
      final f = Fake(lead: leadRow(read: true));
      await pump(tester, f);
      await tester.tap(find.byKey(const Key('add-note')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('note-text')),
        '  Prefers evenings ',
      );
      await tester.tap(find.byKey(const Key('note-save')));
      await tester.pumpAndSettle();
      expect(find.text('Prefers evenings'), findsOneWidget);
      expect(find.text('Note'), findsWidgets);
    });

    testWidgets('an empty note is refused in the dialog', (tester) async {
      final f = Fake(lead: leadRow(read: true));
      await pump(tester, f);
      await tester.tap(find.byKey(const Key('add-note')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('note-save')));
      await tester.pumpAndSettle();
      expect(find.text('A note cannot be empty.'), findsOneWidget);
      expect(f.events, isEmpty);
    });

    testWidgets(
      'edit a note: prefilled, updated; status rows have no edit button',
      (tester) async {
        final f = Fake(
          lead: leadRow(read: true),
          events: [
            event('s1', from: 'new', to: 'contacted', note: 'Called'),
            event('n1', note: 'Old text'),
          ],
        );
        await pump(tester, f);
        expect(find.byTooltip('Edit note'), findsOneWidget);
        await tester.tap(find.byTooltip('Edit note'));
        await tester.pumpAndSettle();
        expect(find.widgetWithText(TextField, 'Old text'), findsOneWidget);
        await tester.enterText(find.byKey(const Key('note-text')), 'New text');
        await tester.tap(find.byKey(const Key('note-save')));
        await tester.pumpAndSettle();
        expect(find.text('New text'), findsOneWidget);
        expect(find.text('Old text'), findsNothing);
      },
    );

    testWidgets('a save failure is reported', (tester) async {
      final f = Fake(lead: leadRow(read: true))..failStatus = 'boom';
      await pump(tester, f);
      await tester.tap(find.byKey(const Key('add-note')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('note-text')), 'x');
      await tester.tap(find.byKey(const Key('note-save')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Could not save the note'), findsOneWidget);
    });
  });
}
