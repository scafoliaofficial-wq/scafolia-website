import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/catalog/catalog_providers.dart';
import 'package:goldfish_aquarium/features/catalog/catalog_repository.dart';

class CountingSource implements CatalogSource {
  int itemCalls = 0;
  bool fail = false;

  @override
  Future<List<Map<String, dynamic>>> categories() async {
    if (fail) throw StateError('offline');
    return [
      {'id': 'c1', 'name': 'Goldfish', 'slug': 'goldfish', 'kind': 'livestock'},
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> items({
    String? categoryId,
    String? kind,
    String? namePattern,
    int? limit,
    bool newestFirst = false,
  }) async {
    itemCalls++;
    return [
      {
        'id': 'i1',
        'name': namePattern ?? 'all',
        'slug': 's',
        'kind': 'livestock',
        'stock_status': 'in_stock',
      },
    ];
  }

  @override
  Future<Map<String, dynamic>?> itemById(String id) async => null;

  @override
  Future<Map<String, dynamic>?> itemBySlug(String slug) async =>
      slug == 'oranda'
      ? {
          'id': 'i1',
          'name': 'Oranda',
          'slug': 'oranda',
          'kind': 'livestock',
          'stock_status': 'in_stock',
        }
      : null;

  @override
  Future<List<Map<String, dynamic>>> variants(String itemId) async => [];

  @override
  Future<List<Map<String, dynamic>>> images(String itemId) async => [];

  @override
  Future<List<Map<String, dynamic>>> imagesForItems(List<String> ids) async =>
      [];

  @override
  Future<List<Map<String, dynamic>>> variantsForItems(List<String> ids) async =>
      const [];
}

ProviderContainer make(CountingSource src) {
  final c = ProviderContainer(
    overrides: [
      catalogRepositoryProvider.overrideWithValue(CatalogRepository(src)),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('categoriesProvider loads categories', () async {
    final c = make(CountingSource());
    c.listen(categoriesProvider, (prev, next) {});
    final cats = await c.read(categoriesProvider.future);
    expect(cats.single.slug, 'goldfish');
  });

  test('categoriesProvider surfaces errors', () async {
    final c = make(CountingSource()..fail = true);
    c.listen(categoriesProvider, (prev, next) {});
    await expectLater(c.read(categoriesProvider.future), throwsStateError);
  });

  test('equal filters share one request; different filters do not', () async {
    final src = CountingSource();
    final c = make(src);
    const a = CatalogFilter(search: 'koi');
    c.listen(itemsProvider(a), (prev, next) {});
    c.listen(
      itemsProvider(const CatalogFilter(search: 'koi')),
      (prev, next) {},
    );
    c.listen(
      itemsProvider(const CatalogFilter(search: 'tetra')),
      (prev, next) {},
    );

    expect((await c.read(itemsProvider(a).future)).single.name, '%koi%');
    await c.read(itemsProvider(const CatalogFilter(search: 'tetra')).future);
    expect(src.itemCalls, 2);
  });

  test('itemDetailProvider: found item and missing item (null)', () async {
    final c = make(CountingSource());
    c.listen(itemDetailProvider('oranda'), (prev, next) {});
    c.listen(itemDetailProvider('ghost'), (prev, next) {});
    expect(
      (await c.read(itemDetailProvider('oranda').future))!.item.name,
      'Oranda',
    );
    expect(await c.read(itemDetailProvider('ghost').future), isNull);
  });
}
