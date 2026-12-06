import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/admin/inventory/item_draft.dart';

void main() {
  test('slugify', () {
    expect(slugify('Red Oranda'), 'red-oranda');
    expect(slugify('  Gold Fish & Co!  '), 'gold-fish-co');
    expect(slugify('Fish -- Food 500g'), 'fish-food-500g');
    expect(slugify('!!!'), '');
  });

  test('validateSlug', () {
    expect(validateSlug('red-oranda'), isNull);
    expect(validateSlug('a1'), isNull);
    for (final bad in [null, '', 'Red', 'a b', '-a', 'a-', 'a--b', 'a_b']) {
      expect(validateSlug(bad), isNotNull, reason: '$bad');
    }
  });

  test('validateItemName', () {
    expect(validateItemName('Oranda'), isNull);
    expect(validateItemName('  '), isNotNull);
    expect(validateItemName('a' * 120), isNull);
    expect(validateItemName('a' * 121), isNotNull);
  });

  test('validatePrice', () {
    expect(validatePrice('99.50', priceOnRequest: false), isNull);
    expect(validatePrice('', priceOnRequest: false), isNull);
    expect(validatePrice('abc', priceOnRequest: false), isNotNull);
    expect(validatePrice('-1', priceOnRequest: false), isNotNull);
    expect(validatePrice('100000000', priceOnRequest: false), isNotNull);
    // Ignored while price on request is on.
    expect(validatePrice('abc', priceOnRequest: true), isNull);
  });

  test('validateCount', () {
    expect(validateCount('0'), isNull);
    expect(validateCount(' 12 '), isNull);
    for (final bad in [null, '', '1.5', '-1', 'x', '1000001']) {
      expect(validateCount(bad), isNotNull, reason: '$bad');
    }
  });

  group('toRow', () {
    const draft = ItemDraft(
      name: ' Oranda ',
      slug: 'oranda',
      kind: 'livestock',
      categoryId: 'c1',
      description: '  ',
      basePrice: 250,
      sku: ' S1 ',
      stockQuantity: 9,
      lowStockThreshold: 2,
      badges: ['Captive-Bred', ' ', 'Captive-Bred', ' Rare '],
    );

    test('trims, turns blanks into null and de-duplicates badges', () {
      final r = draft.toRow(includeStock: true);
      expect(r['name'], 'Oranda');
      expect(r['description'], isNull);
      expect(r['sku'], 'S1');
      expect(r['barcode'], isNull);
      expect(r['badges'], ['Captive-Bred', 'Rare']);
      expect(r['base_price'], 250);
      expect(r['stock_quantity'], 9);
    });

    test('stock is left out when editing', () {
      expect(
        draft.toRow(includeStock: false).containsKey('stock_quantity'),
        isFalse,
      );
    });

    test('price on request clears the stored price', () {
      const por = ItemDraft(
        name: 'X',
        slug: 'x',
        kind: 'livestock',
        basePrice: 500,
        priceOnRequest: true,
      );
      final r = por.toRow(includeStock: true);
      expect(r['base_price'], isNull);
      expect(r['price_on_request'], isTrue);
    });
  });

  test('fromRow reads a catalog_items row', () {
    final d = ItemDraft.fromRow({
      'name': 'Oranda',
      'slug': 'oranda',
      'kind': 'dry_goods',
      'category_id': 'c1',
      'base_price': 12.5,
      'price_on_request': false,
      'stock_quantity': 4,
      'low_stock_threshold': 1,
      'is_published': true,
      'badges': ['A', 'B'],
      'sku': null,
    });
    expect(d.kind, 'dry_goods');
    expect(d.basePrice, 12.5);
    expect(d.sku, '');
    expect(d.badges, ['A', 'B']);
    expect(d.isPublished, isTrue);
  });
}
