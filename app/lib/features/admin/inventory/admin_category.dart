/// A category as managed by the admin (includes how many items use it).
class AdminCategory {
  const AdminCategory({
    required this.id,
    required this.name,
    required this.slug,
    required this.kind,
    required this.sortOrder,
    this.itemCount = 0,
  });

  /// From a `categories` row, optionally with `catalog_items(count)` embedded.
  factory AdminCategory.fromJson(Map<String, dynamic> j) {
    final items = j['catalog_items'];
    var count = 0;
    if (items is List && items.isNotEmpty && items.first is Map) {
      count = ((items.first as Map)['count'] as num?)?.toInt() ?? 0;
    }
    return AdminCategory(
      id: j['id'] as String,
      name: j['name'] as String,
      slug: j['slug'] as String,
      kind: (j['kind'] as String?) ?? 'livestock',
      sortOrder: (j['sort_order'] as num?)?.toInt() ?? 0,
      itemCount: count,
    );
  }

  final String id;
  final String name;
  final String slug;

  /// `livestock` or `dry_goods`.
  final String kind;
  final int sortOrder;
  final int itemCount;

  String get kindLabel => kind == 'livestock' ? 'Livestock' : 'Dry goods';
}

/// Values typed into the category dialog.
class CategoryDraft {
  const CategoryDraft({
    required this.name,
    required this.slug,
    required this.kind,
    required this.sortOrder,
  });

  final String name;
  final String slug;
  final String kind;
  final int sortOrder;

  Map<String, dynamic> toRow() => {
    'name': name.trim(),
    'slug': slug.trim(),
    'kind': kind,
    'sort_order': sortOrder,
  };
}
