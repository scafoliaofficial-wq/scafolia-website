import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/core/format.dart';

void main() {
  group('formatInr', () {
    test('uses Indian digit grouping', () {
      expect(formatInr(0), '₹0');
      expect(formatInr(350), '₹350');
      expect(formatInr(1250), '₹1,250');
      expect(formatInr(125000), '₹1,25,000');
      expect(formatInr(12345678), '₹1,23,45,678');
    });

    test('shows decimals only when fractional', () {
      expect(formatInr(99.5), '₹99.50');
      expect(formatInr(1000.0), '₹1,000');
      expect(formatInr(10.25), '₹10.25');
    });
  });

  group('priceLabel', () {
    test('price on request wins over any price', () {
      expect(priceLabel(500, priceOnRequest: true), 'Price on Request');
    });

    test('missing price is Price on Request, never zero', () {
      expect(priceLabel(null), 'Price on Request');
    });

    test('plain and "from" prices', () {
      expect(priceLabel(350), '₹350');
      expect(priceLabel(350, from: true), 'From ₹350');
    });

    test('from does not apply to price on request', () {
      expect(priceLabel(null, from: true), 'Price on Request');
    });
  });

  group('lowestPrice', () {
    test('ignores price-on-request and null prices', () {
      final low = lowestPrice([
        (price: 800, priceOnRequest: false),
        (price: 350, priceOnRequest: false),
        (price: 100, priceOnRequest: true),
        (price: null, priceOnRequest: false),
      ]);
      expect(low, 350);
    });

    test('is null when nothing has a visible price', () {
      expect(lowestPrice([(price: null, priceOnRequest: true)]), isNull);
      expect(lowestPrice(const []), isNull);
    });
  });
}
