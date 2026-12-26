import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/catalog/catalog_models.dart';
import 'package:goldfish_aquarium/features/catalog/catalog_repository.dart';

class FakeSource implements CatalogSource {
  Map<String, dynamic>? item;
  List<Map<String, dynamic>> variantRows = [];
  List<Map<String, dynamic>> imageRows = [];
  Map<String, dynamic>? lastItemsArgs;
  String? lookedUpId, lookedUpSlug;

  @override
  Future<List<Map<String, dynamic>>> categories() async => [
    {
      'id': 'c1',
      'name': 'Goldfish',
      'slug': 'goldfish',
      'kind': 'livestock',
      'sort_order': 1,
    },
  ];

  @override
  Future<List<Map<String, dynamic>>> items({
    String? categoryId,
    String? kind,
    String? namePattern,
    int? limit,
    bool newestFirst = false,
  }) async {
    lastItemsArgs = {
      'categoryId': categoryId,
      'kind': kind,
      'namePattern': namePattern,
    };
    return [itemRow('i1', 'Oranda')];
  }

  @override
  Future<Map<String, dynamic>?> itemById(String id) async {
    lookedUpId = id;
    return item;
  }

  @override
  Future<Map<String, dynamic>?> itemBySlug(String slug) async {
    lookedUpSlug = slug;
    return item;
  }

  @override
  Future<List<Map<String, dynamic>>> variants(String itemId) async =>
      variantRows;

  @override
  Future<List<Map<String, dynamic>>> images(String itemId) async => imageRows;

  @override
  Future<List<Map<String, dynamic>>> imagesForItems(List<String> ids) async =>
      imageRows;

  @override
  Future<List<Map<String, dynamic>>> variantsForItems(List<String> ids) async =>
      const [];
}

Map<String, dynamic> itemRow(String id, String name) => {
  'id': id,
  'name': name,
  'slug': name.toLowerCase(),
  'kind': 'livestock',
  'stock_status': 'in_stock',
};

void main() {
  listingTests();
  group('likePattern', () {
    test('blank search -> null', () {
      expect(CatalogRepository.likePattern(null), isNull);
      expect(CatalogRepository.likePattern('   '), isNull);
    });
    test('wraps and trims', () {
      expect(CatalogRepository.likePattern('  oranda '), '%oranda%');
    });
    test('escapes LIKE wildcards', () {
      expect(CatalogRepository.likePattern('50%_off'), r'%50\%\_off%');
      expect(CatalogRepository.likePattern(r'a\b'), r'%a\\b%');
    });
  });

  test('CatalogFilter has value equality', () {
    expect(
      const CatalogFilter(categoryId: 'a', search: 'x'),
      const CatalogFilter(categoryId: 'a', search: 'x'),
    );
    expect(
      const CatalogFilter(categoryId: 'a'),
      isNot(const CatalogFilter(categoryId: 'b')),
    );
  });

  test('categories parse', () async {
    final cats = await CatalogRepository(FakeSource()).categories();
    expect(cats.single.name, 'Goldfish');
  });

  test('items passes filters, maps kind to its database value', () async {
    final src = FakeSource();
    final items = await CatalogRepository(src).items(
      const CatalogFilter(
        categoryId: 'c1',
        kind: ItemKind.dryGoods,
        search: 'food',
      ),
    );
    expect(items.single.name, 'Oranda');
    expect(src.lastItemsArgs, {
      'categoryId': 'c1',
      'kind': 'dry_goods',
      'namePattern': '%food%',
    });
  });

  test('items with no filter sends nulls', () async {
    final src = FakeSource();
    await CatalogRepository(src).items();
    expect(src.lastItemsArgs, {
      'categoryId': null,
      'kind': null,
      'namePattern': null,
    });
  });

  group('itemDetail', () {
    const id = '123e4567-e89b-12d3-a456-426614174000';

    test('UUID looks up by id, anything else by slug', () async {
      final src = FakeSource()..item = itemRow(id, 'Oranda');
      final repo = CatalogRepository(src);
      await repo.itemDetail(id);
      expect(src.lookedUpId, id);
      expect(src.lookedUpSlug, isNull);
      await repo.itemDetail('red-oranda');
      expect(src.lookedUpSlug, 'red-oranda');
    });

    test('missing or unpublished item -> null', () async {
      expect(await CatalogRepository(FakeSource()).itemDetail('nope'), isNull);
    });

    test(
      'sorts variants by sort_order, images primary first then sort_order',
      () async {
        final src = FakeSource()
          ..item = itemRow(id, 'Oranda')
          ..variantRows = [
            {
              'id': 'v2',
              'item_id': id,
              'label': '5in',
              'sort_order': 2,
              'stock_status': 'in_stock',
            },
            {
              'id': 'v1',
              'item_id': id,
              'label': '2in',
              'sort_order': 1,
              'stock_status': 'in_stock',
            },
          ]
          ..imageRows = [
            {'id': 'a', 'item_id': id, 'path': 'a.webp', 'sort_order': 0},
            {
              'id': 'b',
              'item_id': id,
              'path': 'b.webp',
              'sort_order': 1,
              'is_primary': true,
            },
            {'id': 'c', 'item_id': id, 'path': 'c.webp', 'sort_order': 2},
          ];
        final d = (await CatalogRepository(src).itemDetail(id))!;
        expect(d.variants.map((v) => v.id), ['v1', 'v2']);
        expect(d.images.map((i) => i.id), ['b', 'a', 'c']);
        expect(d.primaryImage!.id, 'b');
      },
    );

    test('item with no images has no primary image', () async {
      final src = FakeSource()..item = itemRow(id, 'Oranda');
      final d = (await CatalogRepository(src).itemDetail(id))!;
      expect(d.primaryImage, isNull);
      expect(d.variants, isEmpty);
    });
  });
}

class _ListingSource extends FakeSource {
  List<List<String>> askedIds = [];
  List<Map<String, dynamic>> rows = [];
  @override
  Future<List<Map<String, dynamic>>> imagesForItems(List<String> ids) async {
    askedIds.add(ids);
    return rows;
  }
}

void listingTests() {
  group('listing', () {
    test(
      'attaches the primary image path, else first by sort order, else null',
      () async {
        final src = _ListingSource()
          ..rows = [
            {'id': 'a', 'item_id': 'i1', 'path': 'first.webp', 'sort_order': 0},
            {
              'id': 'b',
              'item_id': 'i1',
              'path': 'main.webp',
              'sort_order': 5,
              'is_primary': true,
            },
          ];
        final out = await CatalogRepository(src).listing();
        expect(out.single.item.id, 'i1');
        expect(out.single.imagePath, 'main.webp');
        expect(src.askedIds, [
          ['i1'],
        ]);

        src.rows = [
          {'id': 'x', 'item_id': 'i1', 'path': 'late.webp', 'sort_order': 3},
          {'id': 'y', 'item_id': 'i1', 'path': 'early.webp', 'sort_order': 1},
        ];
        expect(
          (await CatalogRepository(src).listing()).single.imagePath,
          'early.webp',
        );

        src.rows = [];
        expect(
          (await CatalogRepository(src).listing()).single.imagePath,
          isNull,
        );
      },
    );
  });
}
