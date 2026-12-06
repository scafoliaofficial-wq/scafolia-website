import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:goldfish_aquarium/core/router.dart';
import 'package:goldfish_aquarium/features/cart/cart_item.dart';
import 'package:goldfish_aquarium/main.dart';
import 'package:goldfish_aquarium/features/cart/cart_notifier.dart';
import 'package:goldfish_aquarium/features/cart/cart_page.dart';
import 'package:goldfish_aquarium/features/cart/widgets/cart_button.dart';
import 'package:goldfish_aquarium/shared/state_views.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

CartItem line(
  String id, {
  double? price = 100,
  int qty = 1,
  String? variantLabel,
  String? variantId,
}) => CartItem(
  itemId: id,
  variantId: variantId,
  slug: id,
  name: 'Fish $id',
  variantLabel: variantLabel,
  unitPrice: price,
  quantity: qty,
);

Future<ProviderContainer> pumpCart(
  WidgetTester tester,
  List<CartItem> start,
) async {
  tester.view.physicalSize = const Size(900, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (c, s) => const Scaffold(body: CartPage()),
      ),
      GoRoute(path: '/catalog', builder: (c, s) => const Text('catalog list')),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: fakeBackendOverrides(),
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  final c = ProviderScope.containerOf(tester.element(find.byType(CartPage)));
  for (final l in start) {
    c.read(cartProvider.notifier).add(l);
  }
  await tester.pumpAndSettle();
  return c;
}

void main() {
  testWidgets('empty cart shows a message and a way to the catalog', (
    tester,
  ) async {
    await pumpCart(tester, []);
    expect(find.byType(EmptyView), findsOneWidget);
    expect(find.text('Your cart is empty.'), findsOneWidget);
    await tester.tap(find.text('Browse the catalog'));
    await tester.pumpAndSettle();
    expect(find.text('catalog list'), findsOneWidget);
  });

  testWidgets(
    'shows each line with size, unit price, line total and subtotal',
    (tester) async {
      await pumpCart(tester, [
        line('a', price: 450, qty: 2, variantLabel: '3.5 in', variantId: 'v'),
        line('b', price: 1250),
      ]);
      expect(find.text('Fish a'), findsOneWidget);
      expect(find.text('3.5 in'), findsOneWidget);
      expect(find.text('₹450 each'), findsOneWidget);
      expect(find.text('₹900'), findsOneWidget); // 2 x 450
      expect(find.text('₹2,150'), findsOneWidget); // subtotal 900 + 1250
      expect(find.text(unpricedNote), findsNothing);
    },
  );

  testWidgets('price-on-request lines show TBD and explain the subtotal', (
    tester,
  ) async {
    await pumpCart(tester, [line('a', price: 100), line('b', price: null)]);
    expect(find.text('Price on request'), findsOneWidget);
    expect(find.text('TBD'), findsOneWidget); // the line (subtotal is a number)
    expect(find.text('₹100'), findsNWidgets(2)); // line total + subtotal
    expect(find.text(unpricedNote), findsOneWidget);
  });

  testWidgets('only unpriced lines: subtotal is TBD', (tester) async {
    await pumpCart(tester, [line('a', price: null)]);
    expect(find.text('TBD'), findsNWidgets(2)); // line + subtotal
  });

  testWidgets('steppers change quantity, totals follow, minimum is 1', (
    tester,
  ) async {
    final c = await pumpCart(tester, [line('a', price: 100)]);
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.remove_circle_outline),
          )
          .onPressed,
      isNull,
    ); // at 1, cannot go lower

    await tester.tap(find.byTooltip('Increase quantity'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Increase quantity'));
    await tester.pumpAndSettle();
    expect(c.read(cartProvider).single.quantity, 3);
    expect(find.text('₹300'), findsNWidgets(2)); // line total + subtotal

    await tester.tap(find.byTooltip('Decrease quantity'));
    await tester.pumpAndSettle();
    expect(c.read(cartProvider).single.quantity, 2);
  });

  testWidgets('increase is disabled at the maximum quantity', (tester) async {
    await pumpCart(tester, [line('a', qty: maxLineQuantity)]);
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.add_circle_outline),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets(
    'remove deletes one line; removing the last shows the empty state',
    (tester) async {
      final c = await pumpCart(tester, [line('a'), line('b')]);
      await tester.tap(find.byTooltip('Remove Fish a'));
      await tester.pumpAndSettle();
      expect(c.read(cartProvider).map((l) => l.itemId), ['b']);

      await tester.tap(find.byTooltip('Remove Fish b'));
      await tester.pumpAndSettle();
      expect(find.text('Your cart is empty.'), findsOneWidget);
    },
  );

  testWidgets('Clear cart empties it', (tester) async {
    final c = await pumpCart(tester, [line('a'), line('b')]);
    await tester.tap(find.text('Clear cart'));
    await tester.pumpAndSettle();
    expect(c.read(cartProvider), isEmpty);
  });

  testWidgets('narrow phone with a long name does not overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(340, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: fakeBackendOverrides(),
        child: const MaterialApp(home: Scaffold(body: CartPage())),
      ),
    );
    final c = ProviderScope.containerOf(tester.element(find.byType(CartPage)));
    c
        .read(cartProvider.notifier)
        .add(
          CartItem(
            itemId: 'x',
            slug: 'x',
            variantLabel: 'Extra large breeding pair',
            name: 'A very long goldfish name that goes on and on and on',
            unitPrice: 123456,
            quantity: 99,
          ),
        );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  group('CartButton', () {
    testWidgets('shows a count badge only when the cart has items', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: fakeBackendOverrides(),
          child: const MaterialApp(home: Scaffold(body: CartButton())),
        ),
      );
      final c = ProviderScope.containerOf(
        tester.element(find.byType(CartButton)),
      );
      expect(find.text('0'), findsNothing);

      c.read(cartProvider.notifier).add(line('a', qty: 2));
      c.read(cartProvider.notifier).add(line('b'));
      await tester.pump();
      expect(find.text('3'), findsOneWidget);
      expect(find.byTooltip('Cart, 3 items'), findsOneWidget);
    });

    testWidgets('opens /cart', (tester) async {
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (c, s) => const Scaffold(body: CartButton()),
          ),
          GoRoute(path: '/cart', builder: (c, s) => const Text('cart page')),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: fakeBackendOverrides(),
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.tap(find.byType(CartButton));
      await tester.pumpAndSettle();
      expect(find.text('cart page'), findsOneWidget);
    });
  });

  testWidgets(
    '/cart is routed inside the app shell, with the cart button in the bar',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: fakeBackendOverrides(),
          child: const GoldfishApp(),
        ),
      );
      await tester.pumpAndSettle();
      final c = ProviderScope.containerOf(
        tester.element(find.byType(GoldfishApp)),
      );
      expect(find.byType(CartButton), findsOneWidget);

      c.read(routerProvider).go('/cart');
      await tester.pumpAndSettle();
      expect(find.text('Your cart is empty.'), findsOneWidget);

      tester.view.physicalSize = const Size(400, 900);
      await tester.pumpAndSettle();
      expect(find.byType(CartButton), findsOneWidget); // mobile bar too
    },
  );
}
