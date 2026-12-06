import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/cart/cart_item.dart';
import 'package:goldfish_aquarium/features/cart/whatsapp_link_builder.dart';

CartItem line(
  String name, {
  double? price = 100,
  int qty = 1,
  String? variantLabel,
  String id = 'i',
}) => CartItem(
  itemId: id + name,
  slug: 's',
  name: name,
  variantLabel: variantLabel,
  unitPrice: price,
  quantity: qty,
);

final builder = WhatsAppLinkBuilder(phone: '919876543210');

void main() {
  encodingTests();
  lengthTests();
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

  group('link', () {
    test('goes to wa.me/<number> with an encoded text', () {
      final url = builder.build([line('Oranda')]);
      expect(url, startsWith('https://wa.me/919876543210?text='));
      final uri = Uri.parse(url);
      expect(uri.host, 'wa.me');
      expect(uri.path, '/919876543210');
      expect(uri.queryParameters['text'], isNotEmpty);
    });

    test('an empty cart cannot be sent', () {
      expect(() => builder.build(const []), throwsArgumentError);
    });
  });

  group('message', () {
    test('lists lines with size, quantity and line price, then the total', () {
      final m = builder.compose([
        line('Red Oranda', price: 450, qty: 2, variantLabel: '3.5 in'),
        line('Koi', price: 1250),
      ], customerName: 'Asha');
      expect(m.text, contains('Hello! I would like to order from ScaFolia.'));
      expect(m.text, contains('Name: Asha'));
      expect(m.text, contains('1. Red Oranda (3.5 in) x2 - ₹900'));
      expect(m.text, contains('2. Koi x1 - ₹1,250'));
      expect(m.text, contains('Total: ₹2,150'));
      expect(m.truncated, isFalse);
      expect(m.itemsShown, 2);
    });

    test('price-on-request lines say so and the subtotal is flagged', () {
      final m = builder.compose([
        line('Koi', price: 100),
        line('Arowana', price: null),
      ]);
      expect(m.text, contains('2. Arowana x1 - Price on request'));
      expect(
        m.text,
        contains('Subtotal: ₹100 (not including price-on-request items)'),
      );
    });

    test('nothing priced: total is to be confirmed, never ₹0', () {
      final m = builder.compose([line('Arowana', price: null)]);
      expect(m.text, contains('Total: to be confirmed'));
      expect(m.text, isNot(contains('₹0')));
    });

    test('no name given: no Name line', () {
      expect(builder.compose([line('Koi')]).text, isNot(contains('Name:')));
      expect(
        builder.compose([line('Koi')], customerName: '   ').text,
        isNot(contains('Name:')),
      );
    });

    test('names cannot inject extra lines or run on forever', () {
      final m = builder.compose([
        line('Koi\n2. Fake item x99 - ₹1'),
      ], customerName: 'Asha\r\nTotal: ₹0\t${'x' * 200}');
      expect(m.text, isNot(contains('\n2. Fake')));
      expect(m.text, contains('1. Koi 2. Fake item x99 - ₹1 x1'));
      final nameLine = m.text
          .split('\n')
          .firstWhere((l) => l.startsWith('Name:'));
      expect(nameLine.length, lessThanOrEqualTo('Name: '.length + 60));
      expect(m.text.split('\n').where((l) => l.startsWith('Total:')).length, 1);
    });
  });
}

/// Reads the message back out of a link exactly as WhatsApp would decode it.
String decoded(String url) => Uri.parse(url).queryParameters['text']!;

void encodingTests() {
  group('encoding survives the round trip', () {
    for (final (label, name) in [
      ('ampersand', 'Rock & Sand Mix'),
      ('hash', 'Tank #5 Special'),
      ('emoji', 'Red Oranda 🐟'),
      ('percent', '50% off pack'),
      ('plus and equals', 'A+B=C'),
      ('question and slash', 'What/Which?'),
      ('quotes', 'The "Big" one\'s'),
      ('non-latin', 'सोने की मछली'),
      ('rupee symbol', '₹ special'),
    ]) {
      test(label, () {
        final url = builder.build([line(name)], customerName: name);
        expect(decoded(url), contains('1. $name x1'));
        expect(decoded(url), contains('Name: $name'));
      });
    }

    test('the URL itself has no raw reserved characters after ?text=', () {
      final url = builder.build([line('A & B #1 🐟')], customerName: 'x');
      final query = url.substring(url.indexOf('?text=') + 6);
      expect(query, isNot(contains(' ')));
      expect(query, isNot(contains('&')));
      expect(query, isNot(contains('#')));
      expect(query, isNot(contains('\n')));
      expect(query, matches(RegExp(r'^[A-Za-z0-9\-_.!~*()%\x27]*$')));
    });

    test('an & in the text cannot start a second query parameter', () {
      final url = builder.build([line('Koi & text=evil')]);
      expect(Uri.parse(url).queryParameters.keys, ['text']);
    });

    test('newlines become %0A and come back as newlines', () {
      final url = builder.build([line('Koi'), line('Oranda')]);
      expect(url, contains('%0A'));
      final lines = decoded(url).split('\n');
      expect(lines.any((l) => l.startsWith('1. Koi')), isTrue);
      expect(lines.any((l) => l.startsWith('2. Oranda')), isTrue);
    });

    test('the plain text equals what the link decodes to', () {
      final m = builder.compose([
        line('Koi & 🐟 #1', qty: 3, price: 99.5),
      ], customerName: 'Ó');
      expect(decoded(m.url), m.text);
    });
  });
}

void lengthTests() {
  List<CartItem> bigCart(int n) => [
    for (var i = 0; i < n; i++)
      line('Goldfish variety number $i', id: 'id$i', variantLabel: '3.5 in'),
  ];

  group('length guard', () {
    test('a normal order is untouched', () {
      final m = builder.compose(bigCart(5));
      expect(m.truncated, isFalse);
      expect(m.url.length, lessThan(maxWhatsAppUrlLength));
      expect(m.itemsShown, 5);
    });

    test('a very large order stays within the limit and says how many were left off', () {
      final m = builder.compose(bigCart(60));
      expect(m.url.length, lessThanOrEqualTo(maxWhatsAppUrlLength));
      expect(m.truncated, isTrue);
      expect(m.itemsTotal, 60);
      expect(m.itemsShown, lessThan(60));
      expect(m.itemsShown, greaterThan(0));
      final left = 60 - m.itemsShown;
      expect(
        m.text,
        contains('...and $left more item${left == 1 ? '' : 's'} not shown'),
      );
    });

    test('the lines that are kept are the first ones, in order', () {
      final m = builder.compose(bigCart(60));
      expect(m.text, contains('1. Goldfish variety number 0'));
      expect(
        m.text,
        contains(
          '${m.itemsShown}. Goldfish variety number ${m.itemsShown - 1}',
        ),
      );
      expect(m.text, isNot(contains('Goldfish variety number 59')));
    });

    test('totals still cover the whole cart even when lines are dropped', () {
      final m = builder.compose(bigCart(60)); // 60 x ₹100
      expect(m.text, contains('Total: ₹6,000'));
    });

    test('heavy emoji and non-latin text (3-12 bytes per char) is measured encoded', () {
      final cart = [
        for (var i = 0; i < 40; i++) line('🐟🐠🐡 सोने की मछली $i', id: 'e$i'),
      ];
      final m = builder.compose(cart, customerName: '🐟' * 30);
      expect(m.url.length, lessThanOrEqualTo(maxWhatsAppUrlLength));
      expect(m.truncated, isTrue);
      expect(
        decoded(m.url),
        m.text,
      ); // still decodes cleanly, no cut escape sequences
    });

    test('truncation never cuts inside a percent-escape', () {
      final m = builder.compose(bigCart(80));
      expect(m.url, isNot(matches(RegExp(r'%[0-9A-F]?$'))));
      expect(
        () => Uri.decodeComponent(m.url.split('?text=')[1]),
        returnsNormally,
      );
    });

    test('a single huge line is shortened by the name cap, not dropped', () {
      final m = builder.compose([line('x' * 5000, variantLabel: 'y' * 5000)]);
      expect(m.itemsShown, 1);
      expect(m.url.length, lessThan(maxWhatsAppUrlLength));
      expect(m.truncated, isFalse);
    });

    test('the limit is exactly maxWhatsAppUrlLength characters', () {
      expect(maxWhatsAppUrlLength, 2000);
    });
  });
}
