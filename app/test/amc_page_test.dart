import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:goldfish_aquarium/features/cms/amc_page.dart';
import 'package:goldfish_aquarium/features/cms/cms_models.dart';
import 'package:goldfish_aquarium/features/leads/contact_page.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

final tiers = [
  {
    'id': 'b',
    'name': 'Basic',
    'price_text': '₹999/mo',
    'features': ['Water test', 'Filter clean'],
  },
  {
    'id': 'p',
    'name': 'Premium',
    'features': ['Everything in Basic'],
  },
];

Future<void> pump(
  WidgetTester tester, {
  List<Map<String, dynamic>>? rows,
  bool fail = false,
}) async {
  await tester.binding.setSurfaceSize(const Size(1000, 1200));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (c, s) => const Scaffold(body: AmcPage()),
      ),
      GoRoute(
        path: '/contact',
        builder: (c, s) => Scaffold(
          body: ContactPage(
            initialService: s.uri.queryParameters['service'],
            initialMessage: s.uri.queryParameters['message'],
          ),
        ),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: fakeBackendOverrides(
        cmsFetch: (table, {publishedOnly = false}) async {
          if (fail) throw Exception('boom');
          return table == 'amc_tiers' ? (rows ?? tiers) : [];
        },
      ),
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('amcEnquiryPath carries the service and plan name', () {
    final uri = Uri.parse(
      amcEnquiryPath(const AmcTier(id: 'x', name: 'Gold & Co')),
    );
    expect(uri.path, '/contact');
    expect(uri.queryParameters['service'], 'Maintenance/AMC');
    expect(uri.queryParameters['message'], contains('Gold & Co'));
  });

  testWidgets('shows a card per tier with price and features', (tester) async {
    await pump(tester);
    expect(find.text('Basic'), findsOneWidget);
    expect(find.text('₹999/mo'), findsOneWidget);
    expect(find.text('Water test'), findsOneWidget);
    expect(find.text('Premium'), findsOneWidget);
    expect(find.text('Enquire'), findsNWidgets(2));
  });

  testWidgets('each size and price has its own row on a phone', (tester) async {
    await pump(
      tester,
      rows: [
        {
          'id': 'c',
          'name': 'Complete',
          'price_text': '1-2ft: ₹1500 3-4ft: ₹2500 5-6ft: ₹3500',
          'features': ['Water test'],
        },
      ],
    );
    // Wider than most phones: the test font is about twice as wide as the
    // real one, and a price that does not fit goes below its size.
    await tester.binding.setSurfaceSize(const Size(480, 1400));
    await tester.pumpAndSettle();
    var last = 0.0;
    for (final (size, price) in [
      ('1–2 ft', '₹1,500'),
      ('3–4 ft', '₹2,500'),
      ('5–6 ft', '₹3,500'),
    ]) {
      final y = tester.getCenter(find.text(size)).dy;
      expect(tester.getCenter(find.text(price)).dy, y);
      expect(y, greaterThan(last));
      last = y;
    }
    expect(find.text('Enquire').hitTestable(), findsOneWidget);
  });

  testWidgets('Enquire opens the contact form prefilled for that plan', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key('enquire-p')));
    await tester.pumpAndSettle();
    expect(find.byType(ContactPage), findsOneWidget);
    expect(find.text('Maintenance/AMC'), findsOneWidget);
    expect(find.textContaining('Premium AMC plan'), findsOneWidget);
  });

  testWidgets('empty and error states', (tester) async {
    await pump(tester, rows: []);
    expect(find.textContaining('coming soon'), findsOneWidget);
    await pump(tester, fail: true);
    expect(find.text('Could not load our plans.'), findsOneWidget);
  });
}
