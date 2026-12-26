import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase_client.dart';
import 'catalog_models.dart';

/// What the list page can filter by. All fields optional.
class CatalogFilter {
  const CatalogFilter({this.categoryId, this.kind, this.search});

  final String? categoryId;
  final ItemKind? kind;
  final String? search;

  @override
  bool operator ==(Object other) =>
      other is CatalogFilter &&
      other.categoryId == categoryId &&
      other.kind == kind &&
      other.search == search;

  @override
  int get hashCode => Object.hash(categoryId, kind, search);
}

/// An item with everything the detail page needs.
class ItemDetail {
  const ItemDetail({
    required this.item,
    required this.variants,
    required this.images,
  });

  final CatalogItem item;
  final List<Variant> variants;
  final List<ItemImage> images;

  ItemImage? get primaryImage => images.isEmpty ? null : images.first;
}

/// An item in the list, with the path of its main image (if it has one).
class CatalogListEntry {
  const CatalogListEntry({
    required this.item,
    this.imagePath,
    this.variants = const [],
  });

  final CatalogItem item;

  /// Path inside the `public-media` bucket.
  final String? imagePath;

  /// Sizes, for the "From ₹X" price on the card.
  final List<Variant> variants;
}

/// Raw row access. Faked in tests.
abstract class CatalogSource {
  Future<List<Map<String, dynamic>>> categories();

  /// [newestFirst] orders by creation date (newest first) instead of by name.
  Future<List<Map<String, dynamic>>> items({
    String? categoryId,
    String? kind,
    String? namePattern,
    int? limit,
    bool newestFirst = false,
  });
  Future<Map<String, dynamic>?> itemById(String id);
  Future<Map<String, dynamic>?> itemBySlug(String slug);
  Future<List<Map<String, dynamic>>> variants(String itemId);
  Future<List<Map<String, dynamic>>> images(String itemId);

  /// Images for many items at once (one query), in any order.
  Future<List<Map<String, dynamic>>> imagesForItems(List<String> itemIds);

  /// Variants for many items at once (one query), in any order.
  Future<List<Map<String, dynamic>>> variantsForItems(List<String> itemIds);
}

/// Reads only the public views (`catalog_public`, `variants_public`), which
/// hide exact stock and unpublished rows.
class SupabaseCatalogSource implements CatalogSource {
  SupabaseCatalogSource(this._client);
  final SupabaseClient _client;

  @override
  Future<List<Map<String, dynamic>>> categories() =>
      _client.from('categories').select().order('sort_order').order('name');

  @override
  Future<List<Map<String, dynamic>>> items({
    String? categoryId,
    String? kind,
    String? namePattern,
    int? limit,
    bool newestFirst = false,
  }) {
    var q = _client.from('catalog_public').select();
    if (categoryId != null) q = q.eq('category_id', categoryId);
    if (kind != null) q = q.eq('kind', kind);
    if (namePattern != null) q = q.ilike('name', namePattern);
    final ordered = newestFirst
        ? q.order('created_at', ascending: false)
        : q.order('name');
    return limit == null ? ordered : ordered.limit(limit);
  }

  @override
  Future<Map<String, dynamic>?> itemById(String id) =>
      _client.from('catalog_public').select().eq('id', id).maybeSingle();

  @override
  Future<Map<String, dynamic>?> itemBySlug(String slug) =>
      _client.from('catalog_public').select().eq('slug', slug).maybeSingle();

  @override
  Future<List<Map<String, dynamic>>> variants(String itemId) => _client
      .from('variants_public')
      .select()
      .eq('item_id', itemId)
      .order('sort_order');

  @override
  Future<List<Map<String, dynamic>>> images(String itemId) => _client
      .from('item_images')
      .select()
      .eq('item_id', itemId)
      .order('sort_order');

  @override
  Future<List<Map<String, dynamic>>> imagesForItems(List<String> itemIds) =>
      itemIds.isEmpty
      ? Future.value(const [])
      : _client.from('item_images').select().inFilter('item_id', itemIds);

  @override
  Future<List<Map<String, dynamic>>> variantsForItems(List<String> itemIds) =>
      itemIds.isEmpty
      ? Future.value(const [])
      : _client.from('variants_public').select().inFilter('item_id', itemIds);
}

final _uuid = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  caseSensitive: false,
);

class CatalogRepository {
  CatalogRepository(this._source);
  final CatalogSource _source;

  /// `%term%` for a case-insensitive "contains" match, or null for a blank
  /// search. LIKE wildcards typed by the visitor are escaped so `50%` or `_`
  /// search literally instead of matching everything.
  static String? likePattern(String? search) {
    final t = search?.trim() ?? '';
    if (t.isEmpty) return null;
    final escaped = t.replaceAllMapped(RegExp(r'[\\%_]'), (m) => '\\${m[0]}');
    return '%$escaped%';
  }

  Future<List<Category>> categories() async {
    final rows = await _source.categories();
    return rows.map(Category.fromJson).toList();
  }

  Future<List<CatalogItem>> items([
    CatalogFilter filter = const CatalogFilter(),
  ]) async {
    final rows = await _source.items(
      categoryId: filter.categoryId,
      kind: filter.kind == null ? null : _kindValue(filter.kind!),
      namePattern: likePattern(filter.search),
    );
    return rows.map(CatalogItem.fromJson).toList();
  }

  /// Items plus each one's main image path and variants, using one extra
  /// query for each.
  /// The main image is the one flagged primary, else the first by sort order.
  Future<List<CatalogListEntry>> listing([
    CatalogFilter filter = const CatalogFilter(),
  ]) async => _withDetails(await items(filter));

  /// The newest [limit] items, for the home page.
  Future<List<CatalogListEntry>> featured({int limit = 8}) async {
    final rows = await _source.items(limit: limit, newestFirst: true);
    return _withDetails(rows.map(CatalogItem.fromJson).toList());
  }

  Future<List<CatalogListEntry>> _withDetails(List<CatalogItem> items) async {
    if (items.isEmpty) return const [];
    final ids = [for (final i in items) i.id];
    final [rows, variantRows] = await Future.wait([
      _source.imagesForItems(ids),
      _source.variantsForItems(ids),
    ]);
    final variants = <String, List<Variant>>{};
    for (final v in variantRows.map(Variant.fromJson)) {
      (variants[v.itemId] ??= []).add(v);
    }
    final best = <String, ItemImage>{};
    for (final img in rows.map(ItemImage.fromJson)) {
      final cur = best[img.itemId];
      if (cur == null || _betterImage(img, cur)) best[img.itemId] = img;
    }
    return [
      for (final i in items)
        CatalogListEntry(
          item: i,
          imagePath: best[i.id]?.path,
          variants: variants[i.id] ?? const [],
        ),
    ];
  }

  static bool _betterImage(ItemImage a, ItemImage b) {
    if (a.isPrimary != b.isPrimary) return a.isPrimary;
    return a.sortOrder < b.sortOrder;
  }

  /// Looks up by UUID or slug. Returns null when missing or unpublished.
  Future<ItemDetail?> itemDetail(String idOrSlug) async {
    final row = _uuid.hasMatch(idOrSlug)
        ? await _source.itemById(idOrSlug)
        : await _source.itemBySlug(idOrSlug);
    if (row == null) return null;
    final item = CatalogItem.fromJson(row);

    final results = await Future.wait([
      _source.variants(item.id),
      _source.images(item.id),
    ]);
    final variants = results[0].map(Variant.fromJson).toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final images = results[1].map(ItemImage.fromJson).toList()
      ..sort((a, b) {
        if (a.isPrimary != b.isPrimary) return a.isPrimary ? -1 : 1;
        return a.sortOrder.compareTo(b.sortOrder);
      });
    return ItemDetail(item: item, variants: variants, images: images);
  }

  static String _kindValue(ItemKind k) => switch (k) {
    ItemKind.livestock => 'livestock',
    ItemKind.dryGoods => 'dry_goods',
  };
}

final catalogRepositoryProvider = Provider<CatalogRepository>(
  (ref) => CatalogRepository(
    SupabaseCatalogSource(ref.watch(supabaseClientProvider)),
  ),
);
