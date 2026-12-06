/// Used by the stock forecast when an item has no settings of its own. Keep in
/// step with the defaults in the `stock_forecast` database view.
const defaultLeadTimeDays = 7;
const defaultSafetyBuffer = 2;

/// How long a reorder takes to arrive and how much spare stock to keep.
class RestockSettings {
  const RestockSettings({
    this.leadTimeDays = defaultLeadTimeDays,
    this.safetyBuffer = defaultSafetyBuffer,
    this.isCustom = false,
  });

  /// From a `restock_settings` row (null row = the defaults).
  factory RestockSettings.fromRow(Map<String, dynamic>? row) => row == null
      ? const RestockSettings()
      : RestockSettings(
          leadTimeDays:
              (row['lead_time_days'] as num?)?.toInt() ?? defaultLeadTimeDays,
          safetyBuffer:
              (row['safety_buffer'] as num?)?.toInt() ?? defaultSafetyBuffer,
          isCustom: true,
        );

  final int leadTimeDays;
  final int safetyBuffer;

  /// False when the item has no row and the defaults apply.
  final bool isCustom;
}

/// Days between ordering and receiving stock: 0 to 365.
String? validateLeadTime(String? v) {
  final t = (v ?? '').trim();
  if (t.isEmpty) return 'Enter a number of days';
  final n = int.tryParse(t);
  if (n == null) return 'Enter a whole number';
  if (n < 0) return 'Cannot be negative';
  if (n > 365) return 'Max 365 days';
  return null;
}

/// Spare units to keep on top of expected demand: 0 to 100,000.
String? validateSafetyBuffer(String? v) {
  final t = (v ?? '').trim();
  if (t.isEmpty) return 'Enter a number of units';
  final n = int.tryParse(t);
  if (n == null) return 'Enter a whole number';
  if (n < 0) return 'Cannot be negative';
  if (n > 100000) return 'Too large';
  return null;
}
