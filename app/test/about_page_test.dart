import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/cart/url_opener.dart';
import 'package:goldfish_aquarium/features/cms/about_page.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

Future<void> pump(
  WidgetTester tester,
  Map<String, List<Map<String, dynamic>>> data, {
  Set<String> failing = const {},
  List<Uri>? opened,
}) async {
  await tester.binding.setSurfaceSize(const Size(1000, 1200));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...fakeBackendOverrides(
          cmsFetch: (table, {publishedOnly = false}) async {
            if (failing.contains(table)) throw Exception('boom');
            return data[table] ?? [];
          },
        ),
        urlOpenerProvider.overrideWithValue((uri) async {
          opened?.add(uri);
          return true;
        }),
      ],
      child: const MaterialApp(home: Scaffold(body: AboutPage())),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  final full = {
    'founder_profile': [
      {
        'name': 'Suraj Singh',
        'headline': 'Aquarist',
        'bio': 'Loves fish',
        'credentials': 'Certified',
      },
    ],
    'milestones': [
      {'label': 'Tanks built', 'value': 1250, 'suffix': '+'},
    ],
    'press_highlights': [
      {
        'title': 'Featured in Times',
        'source': 'Times',
        'url': 'https://example.test/a',
      },
      {'title': 'Bad link', 'url': 'javascript:alert(1)'},
    ],
  };

  testWidgets('shows founder, milestones and press', (tester) async {
    await pump(tester, full);
    expect(find.text('Suraj Singh'), findsOneWidget);
    expect(find.text('Loves fish'), findsOneWidget);
    expect(find.text('Certified'), findsOneWidget);
    expect(find.text('1,250+'), findsOneWidget);
    expect(find.text('Tanks built'), findsOneWidget);
    expect(find.text('Featured in Times'), findsOneWidget);
  });

  testWidgets('press link opens http(s) only', (tester) async {
    final opened = <Uri>[];
    await pump(tester, full, opened: opened);
    await tester.tap(find.text('Featured in Times'));
    await tester.pump();
    await tester.tap(find.text('Bad link'));
    await tester.pump();
    expect(opened.map((u) => u.toString()), ['https://example.test/a']);
  });

  testWidgets('a failing section is hidden, the rest still shows', (
    tester,
  ) async {
    await pump(tester, full, failing: {'milestones'});
    expect(find.text('Suraj Singh'), findsOneWidget);
    expect(find.byKey(const Key('milestones')), findsNothing);
  });

  testWidgets('nothing published shows the coming-soon message', (
    tester,
  ) async {
    await pump(tester, {});
    expect(find.text('Our story is coming soon.'), findsOneWidget);
  });

  testWidgets('everything failing shows an error with retry', (tester) async {
    await pump(
      tester,
      {},
      failing: {'founder_profile', 'milestones', 'press_highlights'},
    );
    expect(find.text('Could not load this page.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });
}
