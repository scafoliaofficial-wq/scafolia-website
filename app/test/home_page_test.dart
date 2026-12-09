import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:goldfish_aquarium/features/catalog/catalog_page.dart';
import 'package:goldfish_aquarium/features/catalog/widgets/item_card.dart';
import 'package:goldfish_aquarium/features/home/home_page.dart';
import 'package:goldfish_aquarium/features/reviews/widgets/review_carousel.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

Map<String, dynamic> row(String id, String name) => {
  'id': id,
  'name': name,
  'slug': name.toLowerCase(),
  'kind': 'livestock',
  'base_price': 100,
  'stock_status': 'in_stock',
};

final categories = [
  {
    'id': 'c1',
    'name': 'Goldfish',
    'slug': 'goldfish',
    'kind': 'livestock',
    'sort_order': 1,
  },
  {
    'id': 'c2',
    'name': 'Food',
    'slug': 'food',
    'kind': 'dry_goods',
    'sort_order': 2,
  },
];

Future<GoRouter> pumpHome(
  WidgetTester tester,
  FakeCatalogSource src, {
  double width = 1000,
  List<Map<String, dynamic>> reviewRows = const [],
}) async {
  tester.view.physicalSize = Size(width, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (c, s) => const Scaffold(body: HomePage()),
      ),
      GoRoute(
        path: '/catalog',
        builder: (c, s) => Text('catalog ${s.uri.query}'),
      ),
      GoRoute(
        path: '/catalog/:slug',
        builder: (c, s) => Text('detail ${s.pathParameters['slug']}'),
      ),
      GoRoute(path: '/contact', builder: (c, s) => const Text('contact page')),
      GoRoute(path: '/reviews', builder: (c, s) => const Text('reviews page')),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: fakeBackendOverrides(catalog: src, reviewRows: reviewRows),
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  testWidgets('shows hero, offerings, shop categories and new arrivals', (
    tester,
  ) async {
    final src = FakeCatalogSource(
      categoryRows: categories,
      itemRows: [row('1', 'Oranda'), row('2', 'Ranchu')],
    );
    await pumpHome(tester, src);
    expect(find.textContaining('inspire peace'), findsOneWidget);
    expect(find.text(primaryCtaLabel), findsWidgets);
    expect(find.text('Five ways to bring nature indoors'), findsOneWidget);
    expect(find.text('Build your own, with what we use'), findsOneWidget);
    expect(find.text('Goldfish'), findsOneWidget);
    expect(find.byType(ItemCard, skipOffstage: false), findsWidgets);
    expect(src.featuredQueries, [8]); // newest 8 only
  });

  testWidgets('the final Get a Quote opens the contact form', (tester) async {
    final router = await pumpHome(tester, FakeCatalogSource());
    // Eyebrows are set in capitals.
    expect(find.text(finaleEyebrow.toUpperCase()), findsOneWidget);
    // Set on two lines inside the tank on narrower screens.
    expect(
      find.byWidgetPredicate(
        (w) => w is Text && w.data?.replaceAll('\n', ' ') == finaleTitle,
      ),
      findsOneWidget,
    );
    await tester.ensureVisible(find.text(quoteLabel));
    await tester.pumpAndSettle();
    await tester.tap(find.text(quoteLabel));
    await tester.pumpAndSettle();
    expect(find.text('contact page'), findsOneWidget);
    final uri = router.routeInformationProvider.value.uri;
    expect(uri.queryParameters['service'], 'Custom Aquascape Build');
  });

  testWidgets('desktop width lays out over the aquarium without overflow', (
    tester,
  ) async {
    await pumpHome(
      tester,
      FakeCatalogSource(categoryRows: categories, itemRows: [row('1', 'A')]),
      width: 1440,
    );
    expect(tester.takeException(), isNull);
    expect(find.textContaining('inspire peace'), findsOneWidget);
    expect(find.text(primaryCtaLabel), findsOneWidget);
  });

  testWidgets('empty catalog hides the shop section', (tester) async {
    await pumpHome(tester, FakeCatalogSource());
    expect(find.textContaining('inspire peace'), findsOneWidget);
    expect(find.text('Build your own, with what we use'), findsNothing);
  });

  testWidgets('a failing catalog does not break the home page', (tester) async {
    await pumpHome(
      tester,
      FakeCatalogSource(itemRows: [row('1', 'Oranda')], failItems: true),
    );
    expect(find.textContaining('inspire peace'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hero actions and category chips navigate', (tester) async {
    final src = FakeCatalogSource(
      categoryRows: categories,
      itemRows: [row('1', 'Oranda')],
    );

    var router = await pumpHome(tester, src);
    await tester.tap(find.text(primaryCtaLabel).first);
    await tester.pumpAndSettle();
    expect(find.text('contact page'), findsOneWidget);

    router = await pumpHome(tester, src);
    await tester.tap(find.text('Shop plants & supplies'));
    await tester.pumpAndSettle();
    expect(find.text('catalog '), findsOneWidget);

    router = await pumpHome(tester, src);
    await tester.ensureVisible(find.text('Food'));
    await tester.tap(find.text('Food'));
    await tester.pumpAndSettle();
    expect(find.text('catalog category=c2'), findsOneWidget);
    expect(router, isNotNull);
  });

  testWidgets('phone width lays out without overflow', (tester) async {
    final src = FakeCatalogSource(
      categoryRows: categories,
      itemRows: [
        {
          ...row('1', 'A very long goldfish name that wraps'),
          'badges': ['Quarantined (30-Day Protocol)', 'Captive-Bred'],
        },
      ],
    );
    await pumpHome(tester, src, width: 360);
    expect(tester.takeException(), isNull);
  });

  testWidgets('catalog page preselects the category from the link', (
    tester,
  ) async {
    final src = FakeCatalogSource(
      categoryRows: categories,
      itemRows: [row('1', 'Oranda')],
    );
    tester.view.physicalSize = const Size(1000, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: fakeBackendOverrides(catalog: src),
        child: const MaterialApp(
          home: Scaffold(body: CatalogPage(initialCategoryId: 'c2')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(src.itemQueries.last['categoryId'], 'c2');
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Food'))
          .selected,
      isTrue,
    );
  });

  Map<String, dynamic> reviewRow(String id, String name) => {
    'id': id,
    'client_name': name,
    'location_city': 'Pune',
    'service_tag': 'AMC',
    'rating': 5,
    'comment': 'Comment from $name',
    'created_at': '2026-01-02T03:04:05Z',
  };

  testWidgets('approved reviews show as a carousel', (tester) async {
    await pumpHome(
      tester,
      FakeCatalogSource(),
      reviewRows: [reviewRow('a', 'Asha'), reviewRow('b', 'Ravi')],
    );
    expect(find.byType(ReviewCarousel), findsOneWidget);
    // Shown as a quotation, in curly quotes.
    expect(find.text('“Comment from Asha”'), findsOneWidget);
  });

  testWidgets(
    'carousel next arrow moves to the following review; link goes to /reviews',
    (tester) async {
      await pumpHome(
        tester,
        FakeCatalogSource(),
        reviewRows: [
          reviewRow('a', 'Asha'),
          reviewRow('b', 'Ravi'),
          reviewRow('c', 'Meena'),
        ],
      );
      await tester.ensureVisible(find.byTooltip('Next review'));
      await tester.tap(find.byTooltip('Next review'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Previous review'), findsOneWidget);
      await tester.ensureVisible(find.text('Read all reviews'));
      await tester.tap(find.text('Read all reviews'));
      await tester.pumpAndSettle();
      expect(find.text('reviews page'), findsOneWidget);
    },
  );
}
