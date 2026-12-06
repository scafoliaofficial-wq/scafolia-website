/// Why stock changed. Matches the `reason` check in the database.
enum MovementReason {
  sale('Sale'),
  restock('Restock'),
  adjust('Adjustment');

  const MovementReason(this.label);
  final String label;

  static MovementReason fromDb(String? v) => switch (v) {
    'sale' => sale,
    'restock' => restock,
    _ => adjust,
  };
}

/// One line of an item's stock history.
class StockMovement {
  const StockMovement({
    required this.id,
    required this.delta,
    required this.reason,
    required this.createdAt,
    this.variantLabel,
    this.orderId,
  });

  /// From a `stock_movements` row, optionally with `catalog_variants(label)` embedded.
  factory StockMovement.fromJson(Map<String, dynamic> j) {
    final v = j['catalog_variants'];
    return StockMovement(
      id: j['id'] as String,
      delta: (j['delta'] as num).toInt(),
      reason: MovementReason.fromDb(j['reason'] as String?),
      createdAt: DateTime.parse(j['created_at'] as String).toLocal(),
      variantLabel: v is Map ? v['label'] as String? : null,
      orderId: j['order_id'] as String?,
    );
  }

  final String id;

  /// Positive = stock added, negative = stock removed.
  final int delta;
  final MovementReason reason;
  final DateTime createdAt;

  /// Set when the change was to a variant rather than the item itself.
  final String? variantLabel;
  final String? orderId;

  /// "+12" or "-1" (a real minus sign would be nicer to read but copy-paste
  /// into spreadsheets works better with a hyphen).
  String get deltaText => delta > 0 ? '+$delta' : '$delta';
}
