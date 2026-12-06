import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/cms/before_after_slider.dart';
import 'package:goldfish_aquarium/features/cms/portfolio_page.dart';
import 'package:goldfish_aquarium/features/cms/transformations_section.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

Future<void> pump(
  WidgetTester tester,
  Widget page, {
  List<Map<String, dynamic>> rows = const [],
  bool fail = false,
}) async {
  await tester.binding.setSurfaceSize(const Size(1000, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: fakeBackendOverrides(
        cmsFetch: (table, {publishedOnly = false}) async {
          if (table != 'transformations') return [];
          if (fail) throw Exception('boom');
          return rows;
        },
      ),
      child: MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: page)),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

final rows = [
  {
    'id': 'a',
    'before_path': 'b1.webp',
    'after_path': 'a1.webp',
    'caption': 'Green wall',
  },
  {'id': 'b', 'before_path': 'b2.webp', 'after_path': 'a2.webp'},
];

void main() {
  testWidgets('one slider per transformation, caption when present', (
    tester,
  ) async {
    await pump(tester, const TransformationsSection(), rows: rows);
    expect(find.byType(BeforeAfterSlider), findsNWidgets(2));
    expect(find.text('Green wall'), findsOneWidget);
    expect(find.text('Transformations'), findsOneWidget);
  });

  testWidgets('hidden when empty or failing', (tester) async {
    await pump(tester, const TransformationsSection());
    expect(find.byKey(const Key('transformations')), findsNothing);
    await pump(tester, const TransformationsSection(), rows: rows, fail: true);
    expect(find.byKey(const Key('transformations')), findsNothing);
  });

  testWidgets('shown on the portfolio page', (tester) async {
    await pump(
      tester,
      const SizedBox(height: 1400, child: PortfolioPage()),
      rows: rows,
    );
    expect(find.byType(TransformationsSection), findsOneWidget);
  });
}
