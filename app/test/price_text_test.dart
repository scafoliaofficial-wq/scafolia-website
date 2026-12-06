import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/catalog/catalog_models.dart';
import 'package:goldfish_aquarium/features/catalog/widgets/price_text.dart';
import 'package:material_ui/material_ui.dart';

CatalogItem item({double? price, bool onRequest = false}) => CatalogItem(
  id: 'i',
  name: 'X',
  slug: 'x',
  kind: ItemKind.livestock,
  basePrice: price,
  priceOnRequest: onRequest,
  stockStatus: StockStatus.inStock,
);

Variant variant(double? price, {bool onRequest = false}) => Variant(
  id: 'v$price',
  itemId: 'i',
  label: 'L',
  price: price,
  priceOnRequest: onRequest,
  stockStatus: StockStatus.inStock,
);

void main() {
  group('itemPriceLabel', () {
    test('fixed price', () => expect(itemPriceLabel(item(price: 450)), '₹450'));
    test(
      'lakh grouping',
      () => expect(itemPriceLabel(item(price: 125000)), '₹1,25,000'),
    );
    test('price on request flag', () {
      expect(
        itemPriceLabel(item(price: 450, onRequest: true)),
        'Price on Request',
      );
    });
    test('no price at all is never shown as zero', () {
      expect(itemPriceLabel(item()), 'Price on Request');
    });
    test('variants with different prices -> From lowest', () {
      expect(
        itemPriceLabel(item(), [variant(500), variant(300), variant(800)]),
        'From ₹300',
      );
    });
    test('variants all the same price -> plain price', () {
      expect(itemPriceLabel(item(), [variant(300), variant(300)]), '₹300');
    });
    test('some variants on request -> From lowest priced', () {
      expect(
        itemPriceLabel(item(), [variant(300), variant(null, onRequest: true)]),
        'From ₹300',
      );
    });
    test('no variant has a price -> falls back to the item price', () {
      expect(
        itemPriceLabel(item(price: 450), [variant(null, onRequest: true)]),
        '₹450',
      );
      expect(
        itemPriceLabel(item(), [variant(null, onRequest: true)]),
        'Price on Request',
      );
    });
    test('item on request wins over variant prices', () {
      expect(
        itemPriceLabel(item(onRequest: true), [variant(300)]),
        'Price on Request',
      );
    });
  });

  Widget host(Widget child) => MaterialApp(home: Scaffold(body: child));

  group('PriceText widget', () {
    testWidgets('fixed price', (tester) async {
      await tester.pumpWidget(host(PriceText(item: item(price: 1250))));
      expect(find.text('₹1,250'), findsOneWidget);
    });

    testWidgets('from-price when variants differ', (tester) async {
      await tester.pumpWidget(
        host(PriceText(item: item(), variants: [variant(300), variant(500)])),
      );
      expect(find.text('From ₹300'), findsOneWidget);
    });

    testWidgets('price on request', (tester) async {
      await tester.pumpWidget(
        host(PriceText(item: item(price: 450, onRequest: true))),
      );
      expect(find.text('Price on Request'), findsOneWidget);
      expect(find.textContaining('₹'), findsNothing);
    });
  });
}
