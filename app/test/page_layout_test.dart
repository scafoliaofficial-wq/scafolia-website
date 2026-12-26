import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/core/responsive.dart';
import 'package:goldfish_aquarium/features/site/page_layout.dart';
import 'package:goldfish_aquarium/features/site/site_footer.dart';
import 'package:material_ui/material_ui.dart';

Future<void> pump(
  WidgetTester tester,
  Widget body, {
  double width = 1280,
}) async {
  tester.view.physicalSize = Size(width, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(home: Scaffold(body: body)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final width in [360.0, 800.0, 1280.0]) {
    testWidgets('a page has its title, content, invitation and footer at '
        'width $width', (tester) async {
      await pump(
        tester,
        const PublicPage(
          callToAction: true,
          header: PageHeader(eyebrow: 'Label', title: 'Title', intro: 'Intro'),
          child: Text('Content'),
        ),
        width: width,
      );
      expect(find.text('Title'), findsOneWidget);
      expect(find.text('Content'), findsOneWidget);
      expect(find.byType(ClosingCta), findsOneWidget);
      expect(find.byType(SiteFooter), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('narrow content starts at the left edge, not the middle', (
    tester,
  ) async {
    await pump(
      tester,
      const ResponsiveContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [SizedBox(key: Key('narrow'), width: 50, height: 10)],
        ),
      ),
    );
    // (1280 - 1200) / 2 + 32 of padding.
    expect(tester.getTopLeft(find.byKey(const Key('narrow'))).dx, 72);
  });

  testWidgets('cards in a row share the tallest height', (tester) async {
    await pump(
      tester,
      const SingleChildScrollView(
        child: EqualHeightGrid(
          columns: 2,
          children: [
            SizedBox(key: Key('a'), height: 40),
            SizedBox(key: Key('b'), height: 120),
            SizedBox(key: Key('c'), height: 30),
          ],
        ),
      ),
    );
    double h(String k) => tester.getSize(find.byKey(Key(k))).height;
    expect(h('a'), 120);
    expect(h('b'), 120);
    expect(h('c'), 30);
  });
}
