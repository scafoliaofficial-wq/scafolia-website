import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:goldfish_aquarium/features/cart/cart_notifier.dart';
import 'package:goldfish_aquarium/features/cart/widgets/add_to_cart_button.dart';
import 'package:goldfish_aquarium/features/catalog/catalog_models.dart';
import 'package:goldfish_aquarium/features/catalog/item_detail_page.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

CatalogItem item({
  double? price = 450,
  bool onRequest = false,
  StockStatus stock = StockStatus.inStock,
}) => CatalogItem(
  id: 'i1',
  name: 'Red Oranda',
  slug: 'oranda',
  kind: ItemKind.livestock,
  basePrice: price,
  priceOnRequest: onRequest,
  stockStatus: stock,
);

Variant variant(
  String id, {
  double? price,
  bool onRequest = false,
  StockStatus stock = StockStatus.inStock,
}) => Variant(
  id: id,
  itemId: 'i1',
  label: 'Size $id',
  price: price,
  priceOnRequest: onRequest,
  stockStatus: stock,
);

void main() {
  group('addButtonMode', () {
    test('priced and in stock -> add', () {
      expect(addButtonMode(item(), null), AddButtonMode.add);
      expect(
        addButtonMode(item(), variant('a', price: 300)),
        AddButtonMode.add,
      );
      expect(
        addButtonMode(item(stock: StockStatus.lowStock), null),
        AddButtonMode.add,
      );
    });
    test(
      'price on request (item, variant, or no price anywhere) -> ask price',
      () {
        expect(
          addButtonMode(item(onRequest: true), null),
          AddButtonMode.askPrice,
        );
        expect(
          addButtonMode(item(), variant('a', price: 300, onRequest: true)),
          AddButtonMode.askPrice,
        );
        expect(addButtonMode(item(price: null), null), AddButtonMode.askPrice);
        expect(
          addButtonMode(item(price: null), variant('a')),
          AddButtonMode.askPrice,
        );
      },
    );
    test('sold out wins, and the chosen size decides over the item', () {
      expect(
        addButtonMode(item(stock: StockStatus.outOfStock), null),
        AddButtonMode.soldOut,
      );
      expect(
        addButtonMode(
          item(),
          variant('a', price: 1, stock: StockStatus.outOfStock),
        ),
        AddButtonMode.soldOut,
      );
      expect(
        addButtonMode(
          item(stock: StockStatus.outOfStock),
          variant('a', price: 1),
        ),
        AddButtonMode.add,
      );
    });
  });

  group('AddToCartButton', () {
    late ProviderContainer container;

    Future<void> pump(WidgetTester tester, Widget button) async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(home: Scaffold(body: button)),
        ),
      );
    }

    setUp(() {
      container = ProviderContainer();
      addTearDown(container.dispose);
      container.listen(cartProvider, (p, n) {});
    });

    testWidgets('adds the item with its price, and tells the customer', (
      tester,
    ) async {
      await pump(
        tester,
        AddToCartButton(item: item(), imagePath: 'items/a.webp'),
      );
      await tester.tap(find.text('Add to Cart'));
      await tester.pump();

      final cart = container.read(cartProvider);
      expect(cart.single.itemId, 'i1');
      expect(cart.single.unitPrice, 450);
      expect(cart.single.imagePath, 'items/a.webp');
      expect(find.text('Added to cart'), findsOneWidget);
    });

    testWidgets('adding again increases the quantity and says so', (
      tester,
    ) async {
      await pump(tester, AddToCartButton(item: item()));
      await tester.tap(find.text('Add to Cart'));
      await tester.pump();
      await tester.tap(find.text('Add to Cart'));
      await tester.pump();
      expect(container.read(cartProvider).single.quantity, 2);
      expect(
        find.text('Added to cart (2 of this in your cart)'),
        findsOneWidget,
      );
    });

    testWidgets('a chosen size is added with its own price and label', (
      tester,
    ) async {
      await pump(
        tester,
        AddToCartButton(item: item(), variant: variant('v1', price: 300)),
      );
      await tester.tap(find.text('Add to Cart'));
      await tester.pump();
      final line = container.read(cartProvider).single;
      expect(line.key, 'i1:v1');
      expect(line.unitPrice, 300);
      expect(line.variantLabel, 'Size v1');
    });

    testWidgets('price on request: "Ask Price" adds an unpriced line', (
      tester,
    ) async {
      await pump(tester, AddToCartButton(item: item(onRequest: true)));
      expect(find.text('Add to Cart'), findsNothing);
      await tester.tap(find.text('Ask Price'));
      await tester.pump();
      expect(container.read(cartProvider).single.unitPrice, isNull);
      expect(find.textContaining('confirm the price'), findsOneWidget);
    });

    testWidgets('sold out: disabled and adds nothing', (tester) async {
      await pump(
        tester,
        AddToCartButton(item: item(stock: StockStatus.outOfStock)),
      );
      final button = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(button.onPressed, isNull);
      expect(find.text('Out of stock'), findsOneWidget);
      await tester.tap(find.byType(FilledButton), warnIfMissed: false);
      expect(container.read(cartProvider), isEmpty);
    });
  });

  group('on the detail page', () {
    Future<ProviderContainer> pumpDetail(
      WidgetTester tester,
      FakeCatalogSource src,
    ) async {
      tester.view.physicalSize = const Size(1000, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (c, s) =>
                const Scaffold(body: ItemDetailPage(idOrSlug: 'oranda')),
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: fakeBackendOverrides(catalog: src),
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      return ProviderScope.containerOf(
        tester.element(find.byType(ItemDetailPage)),
      );
    }

    testWidgets('the chosen size is what lands in the cart', (tester) async {
      final src = _VariantSource([
        {
          'id': 'a',
          'item_id': 'i1',
          'label': '2 in',
          'price': 300,
          'sort_order': 1,
          'stock_status': 'in_stock',
        },
        {
          'id': 'b',
          'item_id': 'i1',
          'label': '5 in',
          'price': 900,
          'sort_order': 2,
          'stock_status': 'in_stock',
        },
      ]);
      final c = await pumpDetail(tester, src);
      await tester.tap(find.widgetWithText(ChoiceChip, '5 in'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add to Cart'));
      await tester.pump();
      final line = c.read(cartProvider).single;
      expect(line.variantLabel, '5 in');
      expect(line.unitPrice, 900);
    });

    testWidgets('picking a sold-out size disables the button', (tester) async {
      final src = _VariantSource([
        {
          'id': 'a',
          'item_id': 'i1',
          'label': '2 in',
          'price': 300,
          'sort_order': 1,
          'stock_status': 'in_stock',
        },
        {
          'id': 'b',
          'item_id': 'i1',
          'label': '5 in',
          'price': 900,
          'sort_order': 2,
          'stock_status': 'out_of_stock',
        },
      ]);
      await pumpDetail(tester, src);
      expect(find.text('Add to Cart'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, '5 in · sold out'));
      await tester.pumpAndSettle();
      expect(find.text('Add to Cart'), findsNothing);
      expect(find.text('Out of stock'), findsWidgets);
    });
  });
}

class _VariantSource extends FakeCatalogSource {
  _VariantSource(this.rows);
  final List<Map<String, dynamic>> rows;

  @override
  Future<Map<String, dynamic>?> itemBySlug(String slug) async => {
    'id': 'i1',
    'name': 'Red Oranda',
    'slug': 'oranda',
    'kind': 'livestock',
    'stock_status': 'in_stock',
    'base_price': null,
  };

  @override
  Future<List<Map<String, dynamic>>> variants(String itemId) async => rows;
}
