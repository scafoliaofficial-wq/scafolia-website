/// Badges the shop uses most. The admin can also add any text of their own.
const suggestedBadges = [
  'Quarantined 30-Day',
  'Captive-Bred',
  'Limited Import',
];

/// "Gold Fish & Co!" -> "gold-fish-co". Used for the item's web address.
String slugify(String text) {
  final s = text
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return s;
}

String? validateItemName(String? v) {
  final t = (v ?? '').trim();
  if (t.isEmpty) return 'Enter a name';
  if (t.length > 120) return 'Name is too long (max 120)';
  return null;
}

String? validateSlug(String? v) {
  final t = (v ?? '').trim();
  if (t.isEmpty) return 'Enter a URL name';
  if (!RegExp(r'^[a-z0-9]+(-[a-z0-9]+)*$').hasMatch(t)) {
    return 'Use lowercase letters, numbers and single dashes';
  }
  return null;
}

/// Price field. Not needed while "price on request" is on.
String? validatePrice(String? v, {required bool priceOnRequest}) {
  final t = (v ?? '').trim();
  if (priceOnRequest || t.isEmpty) return null;
  final n = double.tryParse(t);
  if (n == null) return 'Enter a number';
  if (n < 0) return 'Price cannot be negative';
  if (n > 99999999.99) return 'Price is too large';
  return null;
}

/// Whole number, 0 or more (stock, low-stock level).
String? validateCount(String? v) {
  final t = (v ?? '').trim();
  if (t.isEmpty) return 'Enter a number';
  final n = int.tryParse(t);
  if (n == null) return 'Enter a whole number';
  if (n < 0) return 'Cannot be negative';
  if (n > 1000000) return 'Too large';
  return null;
}

/// Units to add when restocking: a whole number from 1 to 1,000,000.
String? validateRestockQty(String? v) {
  final t = (v ?? '').trim();
  if (t.isEmpty) return 'Enter how many units arrived';
  final n = int.tryParse(t);
  if (n == null) return 'Enter a whole number';
  if (n < 1) return 'Enter at least 1';
  if (n > 1000000) return 'Too large';
  return null;
}

/// Everything the item form edits.
class ItemDraft {
  const ItemDraft({
    required this.name,
    required this.slug,
    required this.kind,
    this.categoryId,
    this.description = '',
    this.basePrice,
    this.priceOnRequest = false,
    this.sku = '',
    this.barcode = '',
    this.packSpec = '',
    this.stockQuantity = 0,
    this.lowStockThreshold = 3,
    this.isPublished = false,
    this.badges = const [],
  });

  factory ItemDraft.fromRow(Map<String, dynamic> j) => ItemDraft(
    name: j['name'] as String,
    slug: j['slug'] as String,
    kind: (j['kind'] as String?) ?? 'livestock',
    categoryId: j['category_id'] as String?,
    description: (j['description'] as String?) ?? '',
    basePrice: (j['base_price'] as num?)?.toDouble(),
    priceOnRequest: (j['price_on_request'] as bool?) ?? false,
    sku: (j['sku'] as String?) ?? '',
    barcode: (j['barcode'] as String?) ?? '',
    packSpec: (j['pack_spec'] as String?) ?? '',
    stockQuantity: (j['stock_quantity'] as num?)?.toInt() ?? 0,
    lowStockThreshold: (j['low_stock_threshold'] as num?)?.toInt() ?? 3,
    isPublished: (j['is_published'] as bool?) ?? false,
    badges: ((j['badges'] as List?) ?? const []).whereType<String>().toList(),
  );

  final String name;
  final String slug;

  /// `livestock` or `dry_goods`.
  final String kind;
  final String? categoryId;
  final String description;
  final double? basePrice;
  final bool priceOnRequest;
  final String sku;
  final String barcode;
  final String packSpec;
  final int stockQuantity;
  final int lowStockThreshold;
  final bool isPublished;
  final List<String> badges;

  static String? _blankToNull(String s) => s.trim().isEmpty ? null : s.trim();

  /// Row for `catalog_items`. [includeStock] is false when editing an existing
  /// item: stock then changes only through restock / sales so the history stays true.
  Map<String, dynamic> toRow({required bool includeStock}) => {
    'name': name.trim(),
    'slug': slug.trim(),
    'kind': kind,
    'category_id': categoryId,
    'description': _blankToNull(description),
    // A hidden price is never kept: price on request clears it.
    'base_price': priceOnRequest ? null : basePrice,
    'price_on_request': priceOnRequest,
    'sku': _blankToNull(sku),
    'barcode': _blankToNull(barcode),
    'pack_spec': _blankToNull(packSpec),
    'low_stock_threshold': lowStockThreshold,
    'is_published': isPublished,
    'badges': badges
        .map((b) => b.trim())
        .where((b) => b.isNotEmpty)
        .toSet()
        .toList(),
    if (includeStock) 'stock_quantity': stockQuantity,
  };
}

/// A category choice in the form's dropdown.
class CategoryOption {
  const CategoryOption({
    required this.id,
    required this.name,
    required this.kind,
  });

  factory CategoryOption.fromJson(Map<String, dynamic> j) => CategoryOption(
    id: j['id'] as String,
    name: j['name'] as String,
    kind: (j['kind'] as String?) ?? 'livestock',
  );

  final String id;
  final String name;
  final String kind;
}
