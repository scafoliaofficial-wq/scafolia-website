/// How urgently an item or variant needs restocking, from the sales forecast.
enum Urgency {
  /// Will probably run out before a new order could arrive.
  critical('Critical'),

  /// Running down, or below what the lead time and safety buffer call for.
  soon('Soon'),

  /// Enough stock for now.
  ok('OK'),

  /// No sales in the last 30 days, so nothing can be predicted.
  noSales('No recent sales');

  const Urgency(this.label);
  final String label;

  /// Sort key: most urgent first.
  int get rank => switch (this) {
    Urgency.critical => 0,
    Urgency.soon => 1,
    Urgency.ok => 2,
    Urgency.noSales => 3,
  };
}

num? _num(Object? v) => v is num ? v : (v is String ? num.tryParse(v) : null);

/// One line of the `stock_forecast` view (an item without variants, or one variant).
class ForecastRow {
  const ForecastRow({
    required this.itemId,
    this.variantId,
    required this.label,
    required this.stock,
    required this.v7,
    required this.v30,
    this.daysUntilStockout,
    required this.leadTimeDays,
    required this.safetyBuffer,
    required this.suggestedRestock,
  });

  factory ForecastRow.fromJson(Map<String, dynamic> j) => ForecastRow(
    itemId: j['item_id'] as String,
    variantId: j['variant_id'] as String?,
    label: (j['label'] as String?) ?? '',
    stock: _num(j['stock_quantity'])?.toInt() ?? 0,
    v7: _num(j['v7'])?.toDouble() ?? 0,
    v30: _num(j['v30'])?.toDouble() ?? 0,
    daysUntilStockout: _num(j['days_until_stockout'])?.toDouble(),
    leadTimeDays: _num(j['lead_time_days'])?.toInt() ?? 7,
    safetyBuffer: _num(j['safety_buffer'])?.toInt() ?? 2,
    suggestedRestock: _num(j['suggested_restock'])?.toInt() ?? 0,
  );

  final String itemId;
  final String? variantId;
  final String label;
  final int stock;

  /// Units sold per day over the last 7 and 30 days.
  final double v7;
  final double v30;

  /// Null when there were no recent sales.
  final double? daysUntilStockout;
  final int leadTimeDays;
  final int safetyBuffer;
  final int suggestedRestock;

  /// Rules, in order:
  /// 1. No days-until-stockout (no sales)            -> No recent sales
  /// 2. Stock lasts no longer than the lead time     -> Critical
  /// 3. Suggested restock above 0, or stock lasts
  ///    less than twice the lead time                -> Soon
  /// 4. Otherwise                                    -> OK
  Urgency get urgency {
    final dso = daysUntilStockout;
    if (dso == null) return Urgency.noSales;
    if (dso <= leadTimeDays) return Urgency.critical;
    if (suggestedRestock > 0 || dso <= leadTimeDays * 2) return Urgency.soon;
    return Urgency.ok;
  }
}
