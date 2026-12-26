import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/whatsapp/whatsapp_link_builder.dart';

void main() {
  group('phone number', () {
    test('digits only are kept', () {
      expect(
        WhatsAppLinkBuilder(phone: '+91 98765-43210').phone,
        '919876543210',
      );
      expect(
        WhatsAppLinkBuilder(phone: '(91) 98765 43210').phone,
        '919876543210',
      );
    });
    test('too short, too long or empty is rejected', () {
      for (final bad in ['', 'abc', '12345', '1234567890123456', '+']) {
        expect(
          () => WhatsAppLinkBuilder(phone: bad),
          throwsArgumentError,
          reason: bad,
        );
      }
    });
  });

  test('newlines and symbols survive the link', () {
    const text = 'Hi & bye\n#1 = 50% + ₹20?';
    final url = WhatsAppLinkBuilder(phone: '919876543210').chatUrl(text);
    expect(Uri.parse(url).queryParameters, {'text': text});
  });
}
