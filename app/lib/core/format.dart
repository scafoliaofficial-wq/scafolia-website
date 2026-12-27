import 'package:intl/intl.dart';

import 'text/site_text.dart';

String get priceOnRequestLabel => tx('price.on_request');

/// Indian rupee amount with lakh/crore grouping: 125000 -> ₹1,25,000.
/// Whole amounts show no decimals; fractional amounts show two (₹99.50).
String formatInr(num amount) {
  final isWhole = amount == amount.roundToDouble();
  final format = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: isWhole ? 0 : 2,
  );
  return format.format(amount);
}

/// What to show where a price goes.
///
/// - [priceOnRequest] or a missing [price] -> "Price on Request"
///   (a hidden price is never shown as ₹0).
/// - [from] prefixes "From " for items whose variants have different prices.
String priceLabel(
  num? price, {
  bool priceOnRequest = false,
  bool from = false,
}) {
  if (priceOnRequest || price == null) return priceOnRequestLabel;
  final text = formatInr(price);
  return from ? tx('price.from', {'price': text}) : text;
}

/// Lowest visible price across variants, or null when none has a numeric price.
num? lowestPrice(Iterable<({num? price, bool priceOnRequest})> prices) {
  num? lowest;
  for (final p in prices) {
    if (p.priceOnRequest || p.price == null) continue;
    if (lowest == null || p.price! < lowest) lowest = p.price;
  }
  return lowest;
}
