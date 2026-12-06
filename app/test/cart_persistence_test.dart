import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/cart/cart_codec.dart';
import 'package:goldfish_aquarium/features/cart/cart_item.dart';
import 'package:goldfish_aquarium/features/cart/cart_notifier.dart';
import 'package:goldfish_aquarium/features/cart/cart_storage.dart';

CartItem line(
  String id, {
  double? price = 100,
  int qty = 1,
  String? variantId,
  String? name,
}) => CartItem(
  itemId: id,
  variantId: variantId,
  slug: id,
  name: name ?? id,
  unitPrice: price,
  quantity: qty,
);

ProviderContainer make(MemoryCartStorage storage) {
  final c = ProviderContainer(
    overrides: [cartStorageProvider.overrideWithValue(storage)],
  );
  addTearDown(c.dispose);
  c.listen(cartProvider, (p, n) {});
  return c;
}

String wrap(Object items, {int v = cartStorageVersion}) =>
    jsonEncode({'v': v, 'items': items});

void main() {
  group('codec', () {
    test('round-trips a cart', () {
      final items = [
        line('a', qty: 2, variantId: 'v1'),
        line('b', price: null),
      ];
      expect(decodeCart(encodeCart(items)), items);
    });

    test(
      'missing, empty and garbage values give an empty cart, never throw',
      () {
        for (final bad in [
          null,
          '',
          'not json',
          '[]',
          '{}',
          '{"v":1}',
          '{"v":1,"items":5}',
          'null',
        ]) {
          expect(decodeCart(bad), isEmpty, reason: '$bad');
        }
      },
    );

    test('unknown version is ignored', () {
      expect(decodeCart(wrap([line('a').toJson()], v: 99)), isEmpty);
    });

    test('bad lines are skipped, good lines kept', () {
      final saved = wrap([
        line('a').toJson(),
        {'item_id': 5}, // wrong types
        'junk',
        line('b').toJson(),
      ]);
      expect(decodeCart(saved).map((l) => l.itemId), ['a', 'b']);
    });

    test('rejects empty ids/names, negative prices and duplicate lines', () {
      final saved = wrap([
        line('', name: 'x').toJson(),
        line('a', name: '').toJson(),
        line('c', price: -5).toJson(),
        line('d').toJson(),
        line('d', qty: 3).toJson(), // duplicate key
      ]);
      expect(decodeCart(saved).map((l) => l.itemId), ['d']);
    });

    test('tampered quantities are clamped to 1..$maxLineQuantity', () {
      final saved = wrap([
        line('a', qty: 100000).toJson(),
        line('b', qty: -4).toJson(),
        line('c', qty: 0).toJson(),
      ]);
      expect(decodeCart(saved).map((l) => l.quantity), [maxLineQuantity, 1, 1]);
    });

    test('caps the number of lines', () {
      final saved = wrap([for (var i = 0; i < 80; i++) line('i$i').toJson()]);
      expect(decodeCart(saved), hasLength(maxCartLines));
    });
  });

  group('notifier persistence', () {
    test('every change is saved', () {
      final storage = MemoryCartStorage();
      final c = make(storage);
      final n = c.read(cartProvider.notifier);
      n.add(line('a'));
      n.setQty('a', 4);
      expect(decodeCart(storage.value).single.quantity, 4);
      n.clear();
      expect(decodeCart(storage.value), isEmpty);
    });

    test('nothing is written just by starting up', () {
      final storage = MemoryCartStorage();
      make(storage).read(cartProvider);
      expect(storage.writes, 0);
    });

    test('a saved cart is restored on the next visit', () {
      final storage = MemoryCartStorage();
      final first = make(storage);
      first.read(cartProvider.notifier).add(line('a', qty: 2));
      first.read(cartProvider.notifier).add(line('b', price: null));

      final second = make(storage); // new container = page reload
      expect(second.read(cartProvider), [
        line('a', qty: 2),
        line('b', price: null),
      ]);
      expect(second.read(cartCountProvider), 3);
    });

    test(
      'a corrupted saved value starts an empty cart and is then overwritten',
      () {
        final storage = MemoryCartStorage('{{{{ broken');
        final c = make(storage);
        expect(c.read(cartProvider), isEmpty);
        c.read(cartProvider.notifier).add(line('a'));
        expect(decodeCart(storage.value), hasLength(1));
      },
    );
  });
}
