/// How urgently an item needs restocking.
enum StockLevel {
  /// Nothing left to sell.
  out('Out'),

  /// At or below the low-stock level.
  low('Low'),
  ok('OK');

  const StockLevel(this.label);
  final String label;
}

/// One row of the admin inventory list. Unlike the public catalog models this
/// includes drafts and the raw stock numbers.
class AdminItem {
  const AdminItem({
    required this.id,
    required this.name,
    required this.slug,
    required this.kind,
    required this.stockQuantity,
    required this.lowStockThreshold,
    required this.isPublished,
    required this.priceOnRequest,
    this.categoryName,
    this.basePrice,
    this.sku,
    this.variantStocks = const [],
  });

  /// From a `catalog_items` row, optionally with `categories(name)` and
  /// `catalog_variants(stock_quantity)` embedded.
  factory AdminItem.fromJson(Map<String, dynamic> j) {
    final variants = j['catalog_variants'];
    final stocks = variants is List
        ? variants
              .whereType<Map>()
              .map((v) => (v['stock_quantity'] as num?)?.toInt() ?? 0)
              .toList()
        : const <int>[];
    final category = j['categories'];
    return AdminItem(
      id: j['id'] as String,
      name: j['name'] as String,
      slug: j['slug'] as String,
      kind: j['kind'] as String,
      stockQuantity: (j['stock_quantity'] as num?)?.toInt() ?? 0,
      lowStockThreshold: (j['low_stock_threshold'] as num?)?.toInt() ?? 0,
      isPublished: (j['is_published'] as bool?) ?? false,
      priceOnRequest: (j['price_on_request'] as bool?) ?? false,
      categoryName: category is Map ? category['name'] as String? : null,
      basePrice: (j['base_price'] as num?)?.toDouble(),
      sku: j['sku'] as String?,
      variantStocks: stocks,
    );
  }

  final String id;
  final String name;
  final String slug;

  /// `livestock` or `dry_goods`.
  final String kind;
  final String? categoryName;
  final double? basePrice;
  final bool priceOnRequest;
  final String? sku;

  /// Stock of the item itself (variants keep their own, see [variantStockTotal]).
  final int stockQuantity;
  final int lowStockThreshold;
  final bool isPublished;

  /// Stock of each variant (empty when the item has none).
  final List<int> variantStocks;

  int get variantCount => variantStocks.length;
  int get variantStockTotal => variantStocks.fold(0, (a, b) => a + b);

  /// Restocking urgency.
  ///
  /// - No variants: the item's own stock against [lowStockThreshold].
  /// - With variants: the variants are what is sold, so the item's own stock
  ///   is ignored. Out when every variant is empty; Low when any variant is at
  ///   or below the level (even if others are fine); otherwise OK.
  StockLevel get stockLevel {
    if (variantStocks.isEmpty) {
      if (stockQuantity <= 0) return StockLevel.out;
      return stockQuantity <= lowStockThreshold
          ? StockLevel.low
          : StockLevel.ok;
    }
    if (variantStocks.every((s) => s <= 0)) return StockLevel.out;
    return variantStocks.any((s) => s <= lowStockThreshold)
        ? StockLevel.low
        : StockLevel.ok;
  }

  String get kindLabel => kind == 'livestock' ? 'Livestock' : 'Dry goods';
}
