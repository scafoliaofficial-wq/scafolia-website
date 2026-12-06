import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/catalog/catalog_models.dart';

void main() {
  test('Category parses kind dry_goods', () {
    final c = Category.fromJson({
      'id': 'c1',
      'name': 'Food',
      'slug': 'food',
      'kind': 'dry_goods',
      'sort_order': 2,
    });
    expect(c.kind, ItemKind.dryGoods);
    expect(c.sortOrder, 2);
  });

  test(
    'CatalogItem parses a catalog_public row (int price, no stock quantity)',
    () {
      final i = CatalogItem.fromJson({
        'id': 'i1',
        'category_id': 'c1',
        'name': 'Red Oranda',
        'slug': 'red-oranda',
        'description': null,
        'kind': 'livestock',
        'base_price': 450,
        'price_on_request': false,
        'sku': 'GF-1',
        'pack_spec': null,
        'badges': ['Captive-Bred'],
        'stock_status': 'low_stock',
        'created_at': '2026-01-01T10:00:00+00:00',
      });
      expect(i.basePrice, 450.0);
      expect(i.badges, ['Captive-Bred']);
      expect(i.stockStatus, StockStatus.lowStock);
      expect(i.createdAt, isNotNull);
    },
  );

  test('CatalogItem tolerates null price/badges and decimal price', () {
    final i = CatalogItem.fromJson({
      'id': 'i2',
      'name': 'Koi',
      'slug': 'koi',
      'kind': 'livestock',
      'base_price': 99.5,
      'badges': null,
      'stock_status': 'in_stock',
    });
    expect(i.basePrice, 99.5);
    expect(i.badges, isEmpty);
    expect(i.priceOnRequest, isFalse);
    expect(i.categoryId, isNull);
  });

  test('unknown stock status fails safe to out of stock', () {
    final i = CatalogItem.fromJson({
      'id': 'i3',
      'name': 'X',
      'slug': 'x',
      'kind': 'dry_goods',
      'stock_status': 'plenty',
    });
    expect(i.stockStatus, StockStatus.outOfStock);
  });

  test('Variant and ItemImage parse', () {
    final v = Variant.fromJson({
      'id': 'v1',
      'item_id': 'i1',
      'label': '3.5 in',
      'size_class': 'M',
      'price': 300,
      'price_on_request': false,
      'sort_order': 1,
      'stock_status': 'in_stock',
    });
    expect(v.sizeClass, 'M');
    expect(v.price, 300.0);
    final img = ItemImage.fromJson({
      'id': 'm1',
      'item_id': 'i1',
      'path': 'items/ab12.webp',
      'is_primary': true,
    });
    expect(img.isPrimary, isTrue);
    expect(img.alt, isNull);
  });

  test('toJson round-trips with snake_case keys', () {
    final i = CatalogItem.fromJson({
      'id': 'i1',
      'name': 'A',
      'slug': 'a',
      'kind': 'dry_goods',
      'stock_status': 'out_of_stock',
      'price_on_request': true,
    });
    final json = i.toJson();
    expect(json['stock_status'], 'out_of_stock');
    expect(json['kind'], 'dry_goods');
    expect(json['price_on_request'], true);
  });
}
