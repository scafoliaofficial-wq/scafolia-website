import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/cart/cart_item.dart';
import 'package:goldfish_aquarium/features/cart/cart_notifier.dart';
import 'package:goldfish_aquarium/features/catalog/catalog_models.dart';

CatalogItem catalogItem({
  String id = 'i1',
  double? price = 450,
  bool onRequest = false,
}) => CatalogItem(
  id: id,
  name: 'Oranda $id',
  slug: 'oranda-$id',
  kind: ItemKind.livestock,
  basePrice: price,
  priceOnRequest: onRequest,
  stockStatus: StockStatus.inStock,
);

Variant variant(String id, {double? price, bool onRequest = false}) => Variant(
  id: id,
  itemId: 'i1',
  label: 'Size $id',
  price: price,
  priceOnRequest: onRequest,
  stockStatus: StockStatus.inStock,
);

CartItem line(
  String id, {
  double? price = 100,
  int qty = 1,
  String? variantId,
}) => CartItem(
  itemId: id,
  variantId: variantId,
  slug: id,
  name: id,
  unitPrice: price,
  quantity: qty,
);

ProviderContainer make() {
  final c = ProviderContainer();
  addTearDown(c.dispose);
  c.listen(cartProvider, (prev, next) {});
  return c;
}

void main() {
  group('CartItem.from', () {
    test('uses the item price when there is no variant', () {
      final c = CartItem.from(catalogItem(price: 450));
      expect(c.unitPrice, 450);
      expect(c.key, 'i1');
      expect(c.variantLabel, isNull);
    });
    test('uses the variant price and label, and a variant-specific key', () {
      final c = CartItem.from(
        catalogItem(),
        variant: variant('v1', price: 300),
      );
      expect(c.unitPrice, 300);
      expect(c.variantLabel, 'Size v1');
      expect(c.key, 'i1:v1');
    });
    test('variant without a price falls back to the item price', () {
      expect(
        CartItem.from(
          catalogItem(price: 450),
          variant: variant('v1'),
        ).unitPrice,
        450,
      );
    });
    test('price on request (item or variant) has no unit price', () {
      expect(CartItem.from(catalogItem(onRequest: true)).unitPrice, isNull);
      expect(
        CartItem.from(
          catalogItem(),
          variant: variant('v', price: 300, onRequest: true),
        ).unitPrice,
        isNull,
      );
      expect(CartItem.from(catalogItem(price: null)).unitPrice, isNull);
    });
  });

  group('totals', () {
    test('lineTotal multiplies; unpriced is null', () {
      expect(line('a', price: 100, qty: 3).lineTotal, 300);
      expect(line('a', price: null).lineTotal, isNull);
    });
    test('subtotal skips unpriced lines and flags them', () {
      final items = [
        line('a', price: 100, qty: 2),
        line('b', price: null),
        line('c', price: 50),
      ];
      expect(cartSubtotal(items), 250);
      expect(hasUnpricedLines(items), isTrue);
      expect(hasUnpricedLines([line('a')]), isFalse);
      expect(cartSubtotal(const []), 0);
    });
    test('piece count sums quantities', () {
      expect(cartPieceCount([line('a', qty: 2), line('b', qty: 3)]), 5);
    });
  });

  group('CartNotifier', () {
    test('starts empty', () => expect(make().read(cartProvider), isEmpty));

    test('add appends in order', () {
      final c = make();
      c.read(cartProvider.notifier).add(line('a'));
      c.read(cartProvider.notifier).add(line('b'));
      expect(c.read(cartProvider).map((l) => l.itemId), ['a', 'b']);
    });

    test(
      'adding the same item+size again increases quantity, keeps position',
      () {
        final c = make();
        final n = c.read(cartProvider.notifier);
        n.add(line('a', qty: 2));
        n.add(line('b'));
        n.add(line('a', qty: 3));
        expect(c.read(cartProvider).map((l) => (l.itemId, l.quantity)), [
          ('a', 5),
          ('b', 1),
        ]);
      },
    );

    test('same item, different sizes are separate lines', () {
      final c = make();
      final n = c.read(cartProvider.notifier);
      n.add(line('a', variantId: 'v1'));
      n.add(line('a', variantId: 'v2'));
      n.add(line('a'));
      expect(c.read(cartProvider), hasLength(3));
    });

    test('quantity is capped at $maxLineQuantity, on add and on merge', () {
      final c = make();
      final n = c.read(cartProvider.notifier);
      n.add(line('a', qty: 500));
      expect(c.read(cartProvider).single.quantity, maxLineQuantity);
      n.add(line('a', qty: 10));
      expect(c.read(cartProvider).single.quantity, maxLineQuantity);
    });

    test('adding with zero or negative quantity adds one', () {
      final c = make();
      c.read(cartProvider.notifier).add(line('a', qty: 0));
      expect(c.read(cartProvider).single.quantity, 1);
    });

    test('setQty changes, caps, and removes at zero or below', () {
      final c = make();
      final n = c.read(cartProvider.notifier);
      n.add(line('a'));
      n.setQty('a', 7);
      expect(c.read(cartProvider).single.quantity, 7);
      n.setQty('a', 1000);
      expect(c.read(cartProvider).single.quantity, maxLineQuantity);
      n.setQty('a', 0);
      expect(c.read(cartProvider), isEmpty);
    });

    test('setQty / remove on an unknown key do nothing', () {
      final c = make();
      final n = c.read(cartProvider.notifier);
      n.add(line('a'));
      n.setQty('zzz', 5);
      n.remove('zzz');
      expect(c.read(cartProvider).single.quantity, 1);
    });

    test('remove and clear', () {
      final c = make();
      final n = c.read(cartProvider.notifier);
      n.add(line('a'));
      n.add(line('b'));
      n.remove('a');
      expect(c.read(cartProvider).map((l) => l.itemId), ['b']);
      n.clear();
      expect(c.read(cartProvider), isEmpty);
    });

    test('state is never mutated in place (old snapshots stay valid)', () {
      final c = make();
      final n = c.read(cartProvider.notifier);
      n.add(line('a'));
      final before = c.read(cartProvider);
      n.add(line('b'));
      expect(before, hasLength(1));
    });

    test('count and subtotal providers follow the cart', () {
      final c = make();
      c.listen(cartCountProvider, (p, n) {});
      c.listen(cartSubtotalProvider, (p, n) {});
      final n = c.read(cartProvider.notifier);
      n.add(line('a', price: 100, qty: 2));
      n.add(line('b', price: null));
      expect(c.read(cartCountProvider), 3);
      expect(c.read(cartSubtotalProvider), 200);
    });
  });

  test('CartItem JSON round-trips (needed for saving the cart)', () {
    final original = CartItem.from(
      catalogItem(),
      variant: variant('v1', price: 300),
      quantity: 2,
    );
    final json = original.toJson();
    expect(json['item_id'], 'i1');
    expect(json['unit_price'], 300);
    expect(CartItem.fromJson(json), original);
  });
}
