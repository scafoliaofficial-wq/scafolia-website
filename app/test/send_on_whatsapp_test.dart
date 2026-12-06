import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/cart/cart_item.dart';
import 'package:goldfish_aquarium/features/cart/cart_notifier.dart';
import 'package:goldfish_aquarium/features/cart/cart_page.dart';
import 'package:goldfish_aquarium/features/cart/customer_validation.dart';
import 'package:goldfish_aquarium/features/cart/order_repository.dart';
import 'package:goldfish_aquarium/features/cart/url_opener.dart';
import 'package:goldfish_aquarium/features/cart/whatsapp_link_builder.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

CartItem line(String name, {double? price = 450, int qty = 1}) => CartItem(
  itemId: name,
  slug: name,
  name: name,
  unitPrice: price,
  quantity: qty,
);

class Harness {
  final events = <String>[];
  final rows = <Map<String, dynamic>>[];
  final opened = <Uri>[];
  Completer<void>? insertGate;
  Object? insertError;
  bool openResult = true;
  bool withBuilder = true;

  List<Override> get overrides => [
    ...fakeBackendOverrides(),
    orderRepositoryProvider.overrideWithValue(
      OrderRepository((row) async {
        events.add('insert');
        rows.add(row);
        if (insertGate != null) await insertGate!.future;
        if (insertError != null) throw insertError!;
      }),
    ),
    urlOpenerProvider.overrideWithValue((uri) async {
      events.add('open');
      opened.add(uri);
      return openResult;
    }),
    if (withBuilder)
      whatsAppLinkBuilderProvider.overrideWithValue(
        WhatsAppLinkBuilder(phone: '919876543210'),
      ),
  ];
}

Future<ProviderContainer> pumpCart(
  WidgetTester tester,
  Harness h,
  List<CartItem> cart,
) async {
  tester.view.physicalSize = const Size(900, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: h.overrides,
      child: const MaterialApp(home: Scaffold(body: CartPage())),
    ),
  );
  final c = ProviderScope.containerOf(tester.element(find.byType(CartPage)));
  for (final l in cart) {
    c.read(cartProvider.notifier).add(l);
  }
  await tester.pumpAndSettle();
  return c;
}

Future<void> fill(
  WidgetTester tester, {
  String name = 'Asha',
  String phone = '+91 98765 43210',
}) async {
  await tester.enterText(find.widgetWithText(TextFormField, 'Your name'), name);
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Phone number'),
    phone,
  );
}

Future<void> press(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Send on WhatsApp'));
  await tester.tap(find.text('Send on WhatsApp'));
  await tester.pump();
}

void main() {
  group('validators', () {
    test('name', () {
      expect(validateCustomerName(null), isNotNull);
      expect(validateCustomerName('   '), isNotNull);
      expect(validateCustomerName('x' * 101), isNotNull);
      expect(validateCustomerName(' Asha '), isNull);
      expect(validateCustomerName('x' * 100), isNull);
    });
    test('phone matches the database rule', () {
      for (final ok in [
        '9876543210',
        '+91 98765 43210',
        '+91-98765-43210',
        '1234567',
      ]) {
        expect(validateCustomerPhone(ok), isNull, reason: ok);
      }
      for (final bad in [
        '',
        '  ',
        '12345',
        'abc',
        '98765 4321 0abc',
        '+91 (98765) 43210',
        '1234567890123456789',
        '98+76543210',
      ]) {
        expect(validateCustomerPhone(bad), isNotNull, reason: bad);
      }
    });
  });

  group('OrderRepository', () {
    test('saves a lead with source order', () async {
      final rows = <Map<String, dynamic>>[];
      await OrderRepository((r) async => rows.add(r))
          .submit(name: 'Asha', phone: '9876543210', message: 'hello');
      expect(rows.single, {
        'name': 'Asha',
        'phone': '9876543210',
        'message': 'hello',
        'source': 'order',
      });
    });
    test('cuts a too-long message to the database limit', () async {
      final rows = <Map<String, dynamic>>[];
      await OrderRepository((r) async => rows.add(r))
          .submit(name: 'A', phone: '9876543210', message: 'x' * 5000);
      expect(
        (rows.single['message'] as String).length,
        maxInquiryMessageLength,
      );
    });
  });

  testWidgets('saves the lead and opens WhatsApp with the order', (
    tester,
  ) async {
    final h = Harness();
    await pumpCart(tester, h, [line('Red Oranda', qty: 2)]);
    await fill(tester);
    await press(tester);
    await tester.pumpAndSettle();

    expect(h.rows.single['source'], 'order');
    expect(h.rows.single['name'], 'Asha');
    expect(h.rows.single['phone'], '+91 98765 43210');
    expect(h.rows.single['message'], contains('1. Red Oranda x2 - ₹900'));

    final url = h.opened.single;
    expect(url.host, 'wa.me');
    expect(url.path, '/919876543210');
    expect(url.queryParameters['text'], contains('Name: Asha'));
    expect(url.queryParameters['text'], contains('Red Oranda x2'));
    expect(find.textContaining('WhatsApp is open'), findsOneWidget);
  });

  testWidgets('the save starts first, and WhatsApp does not wait for it', (
    tester,
  ) async {
    final h = Harness()..insertGate = Completer<void>(); // save never finishes
    await pumpCart(tester, h, [line('Koi')]);
    await fill(tester);
    await press(tester);
    await tester.pump();

    expect(h.events, ['insert', 'open']); // order, and no waiting
    h.insertGate!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('a failed save does not stop the order', (tester) async {
    final h = Harness()..insertError = StateError('rate limit');
    await pumpCart(tester, h, [line('Koi')]);
    await fill(tester);
    await press(tester);
    await tester.pumpAndSettle();
    expect(h.opened, hasLength(1));
    expect(find.textContaining('rate limit'), findsNothing);
    expect(find.textContaining('could not open'), findsNothing);
  });

  testWidgets('invalid fields block both the save and WhatsApp', (
    tester,
  ) async {
    final h = Harness();
    await pumpCart(tester, h, [line('Koi')]);
    await press(tester);
    expect(find.text('Please enter your name'), findsOneWidget);
    expect(find.text('Please enter your phone number'), findsOneWidget);

    await fill(tester, phone: 'abc');
    await press(tester);
    expect(find.textContaining('valid phone'), findsOneWidget);
    expect(h.events, isEmpty);
  });

  testWidgets(
    'if WhatsApp cannot be opened the customer is told, cart is kept',
    (tester) async {
      final h = Harness()..openResult = false;
      final c = await pumpCart(tester, h, [line('Koi')]);
      await fill(tester);
      await press(tester);
      await tester.pumpAndSettle();
      expect(find.textContaining('could not open WhatsApp'), findsOneWidget);
      expect(find.textContaining('WhatsApp is open'), findsNothing);
      expect(c.read(cartProvider), hasLength(1));
    },
  );

  testWidgets('the cart is kept after sending', (tester) async {
    final h = Harness();
    final c = await pumpCart(tester, h, [line('Koi')]);
    await fill(tester);
    await press(tester);
    await tester.pumpAndSettle();
    expect(c.read(cartProvider), hasLength(1));
  });

  testWidgets('a double tap sends once', (tester) async {
    final h = Harness()..insertGate = Completer<void>();
    await pumpCart(tester, h, [line('Koi')]);
    await fill(tester);
    await press(tester);
    await tester.tap(find.byType(FilledButton).last, warnIfMissed: false);
    await tester.pump();
    h.insertGate!.complete();
    await tester.pumpAndSettle();
    expect(h.rows, hasLength(1));
    expect(h.opened, hasLength(1));
  });

  testWidgets(
    'missing WhatsApp number shows a friendly message and sends nothing',
    (tester) async {
      final h = Harness()..withBuilder = false;
      tester.view.physicalSize = const Size(900, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...h.overrides,
            whatsAppLinkBuilderProvider.overrideWith(
              (ref) => throw StateError('Missing WHATSAPP_NUMBER'),
            ),
          ],
          child: const MaterialApp(home: Scaffold(body: CartPage())),
        ),
      );
      final c = ProviderScope.containerOf(
        tester.element(find.byType(CartPage)),
      );
      c.read(cartProvider.notifier).add(line('Koi'));
      await tester.pumpAndSettle();
      await fill(tester);
      await press(tester);
      await tester.pumpAndSettle();
      expect(find.textContaining('not set up yet'), findsOneWidget);
      expect(find.textContaining('WHATSAPP_NUMBER'), findsNothing);
      expect(h.events, isEmpty);
    },
  );

  testWidgets(
    'an order too long for one link is saved up to the database limit',
    (tester) async {
      final h = Harness();
      await pumpCart(tester, h, [
        for (var i = 0; i < 60; i++) line('Goldfish variety number $i'),
      ]);
      await fill(tester);
      await press(tester);
      await tester.pumpAndSettle();
      // The database accepts 2000 characters, so the saved copy is cut there;
      // the start of the order (and the customer's name) is kept.
      final saved = h.rows.single['message'] as String;
      expect(saved.length, maxInquiryMessageLength);
      expect(saved, contains('1. Goldfish variety number 0'));
      expect(saved, endsWith('…'));
      expect(
        h.opened.single.toString().length,
        lessThanOrEqualTo(maxWhatsAppUrlLength),
      );
    },
  );
}
