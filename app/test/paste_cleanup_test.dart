import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/admin/inventory/item_draft.dart';
import 'package:goldfish_aquarium/shared/customer_validation.dart';
import 'package:goldfish_aquarium/shared/paste_cleanup.dart';

void main() {
  test('pasted phone numbers become ones the form accepts', () {
    for (final (pasted, wanted) in [
      ('\u202A+91\u00A098765\u201143210\u202C', '+91 98765-43210'),
      ('(+91) 98765.43210', '+91 9876543210'),
      ('+91 98765 43210', '+91 98765 43210'),
    ]) {
      expect(cleanPhone(pasted), wanted);
      expect(validateCustomerPhone(cleanPhone(pasted)), isNull);
    }
    expect(validateCustomerPhone(cleanPhone('98765abcde')), isNotNull);
  });

  test('pasted prices become plain numbers', () {
    for (final (pasted, wanted) in [
      ('₹1,500', '1500'),
      ('Rs. 1,500/-', '1500'),
      ('1,00,000.50', '100000.50'),
      ('99.5', '99.5'),
    ]) {
      expect(cleanPrice(pasted), wanted);
      expect(validatePrice(cleanPrice(pasted), priceOnRequest: false), isNull);
    }
    // Nonsense is still reported, not silently changed into a price.
    for (final bad in ['abc', '-5', '1500 or 2000 each', '₹1,500 ₹2,000']) {
      expect(
        validatePrice(cleanPrice(bad), priceOnRequest: false),
        isNotNull,
        reason: bad,
      );
    }
  });

  test('the cursor stays after the pasted text', () {
    final v = priceInput.single.formatEditUpdate(
      TextEditingValue.empty,
      const TextEditingValue(
        text: '₹1,5005',
        selection: TextSelection.collapsed(offset: 6),
      ),
    );
    expect(v.text, '15005');
    expect(v.selection.baseOffset, 4);
  });
}
