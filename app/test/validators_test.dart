import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/cart/customer_validation.dart';

void main() {
  group('validateCustomerName', () {
    test('rejects null, empty and whitespace', () {
      expect(validateCustomerName(null), isNotNull);
      expect(validateCustomerName(''), isNotNull);
      expect(validateCustomerName('   '), isNotNull);
    });

    test('accepts a normal name and trims', () {
      expect(validateCustomerName('Asha'), isNull);
      expect(validateCustomerName('  Asha Rao  '), isNull);
    });

    test('allows exactly 100 characters, rejects 101', () {
      expect(validateCustomerName('a' * 100), isNull);
      expect(validateCustomerName('a' * 101), isNotNull);
    });
  });

  group('validateCustomerPhone', () {
    test('rejects null, empty and whitespace', () {
      expect(validateCustomerPhone(null), isNotNull);
      expect(validateCustomerPhone(''), isNotNull);
      expect(validateCustomerPhone('  '), isNotNull);
    });

    test('accepts common formats', () {
      expect(validateCustomerPhone('9876543210'), isNull);
      expect(validateCustomerPhone('+919876543210'), isNull);
      expect(validateCustomerPhone('+91 98765 43210'), isNull);
      expect(validateCustomerPhone('98765-43210'), isNull);
    });

    test('rejects letters, symbols and a misplaced +', () {
      expect(validateCustomerPhone('98765abcde'), isNotNull);
      expect(validateCustomerPhone('(987) 654 3210'), isNotNull);
      expect(validateCustomerPhone('98765+43210'), isNotNull);
    });

    test('length bounds: 7 ok, 6 too short, 16 ok, 17 too long', () {
      expect(validateCustomerPhone('1234567'), isNull);
      expect(validateCustomerPhone('123456'), isNotNull);
      expect(validateCustomerPhone('1' * 16), isNull);
      expect(validateCustomerPhone('1' * 17), isNotNull);
    });
  });
}
