// Real-browser check for the cart's localStorage storage (ORD-02).
// Run with: python -I app/tool/browser_check/run_check.py cart_storage
import 'dart:js_interop';

import 'package:goldfish_aquarium/features/cart/cart_codec.dart';
import 'package:goldfish_aquarium/features/cart/cart_item.dart';
import 'package:goldfish_aquarium/features/cart/cart_storage.dart';
import 'package:web/web.dart' as web;

final lines = <String>[];

void check(String name, bool ok, [String detail = '']) => lines.add(
  '${ok ? 'PASS' : 'FAIL'} $name${detail.isEmpty ? '' : ' ($detail)'}',
);

void run() {
  web.window.localStorage.removeItem(cartStorageKey);
  final storage = createDefaultCartStorage();

  check(
    'default storage is the browser one (not memory)',
    storage is! MemoryCartStorage,
  );
  check('empty before anything is saved', storage.read() == null);

  final items = [
    const CartItem(
      itemId: 'i1',
      variantId: 'v1',
      slug: 'oranda',
      name: 'Red Oranda 🐟 & co #1',
      unitPrice: 450,
      quantity: 2,
    ),
    const CartItem(itemId: 'i2', slug: 'koi', name: 'Koi', quantity: 1),
  ];
  storage.write(encodeCart(items));

  check(
    'value is really in localStorage under the expected key',
    web.window.localStorage.getItem(cartStorageKey) == encodeCart(items),
  );
  check('read returns what was written', storage.read() == encodeCart(items));
  check(
    'a new storage object sees the same data (as after a reload)',
    createDefaultCartStorage().read() == encodeCart(items),
  );

  final restored = decodeCart(createDefaultCartStorage().read());
  check(
    'cart restores exactly, incl. emoji, & and #',
    restored.length == 2 && restored[0] == items[0] && restored[1] == items[1],
  );

  web.window.localStorage.setItem(cartStorageKey, '{{{ broken');
  check(
    'corrupted value restores as an empty cart',
    decodeCart(storage.read()).isEmpty,
  );

  web.window.localStorage.removeItem(cartStorageKey);
}

Future<void> main() async {
  try {
    run();
  } catch (e, st) {
    lines.add('FAIL unexpected error: $e\n$st');
  }
  lines.add('DONE');
  final report = lines.join('\n');
  web.document.getElementById('result')?.textContent = report;
  await web.window
      .fetch('/result'.toJS, web.RequestInit(method: 'POST', body: report.toJS))
      .toDart;
}
