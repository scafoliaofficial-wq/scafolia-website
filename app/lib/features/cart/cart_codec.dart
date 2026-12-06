import 'dart:convert';

import 'cart_item.dart';

/// Bumped if the saved format changes; unknown versions are ignored.
const int cartStorageVersion = 1;

/// Most lines a saved cart may hold. Guards against a huge or tampered value.
const int maxCartLines = 50;

String encodeCart(List<CartItem> items) => jsonEncode({
  'v': cartStorageVersion,
  'items': [for (final i in items) i.toJson()],
});

/// Reads a saved cart. Anything unreadable (missing, corrupted, wrong
/// version, edited by hand) gives an empty cart or skips just the bad lines;
/// it never throws, so a bad value in the browser cannot break the app.
List<CartItem> decodeCart(String? saved) {
  if (saved == null || saved.isEmpty) return const [];
  try {
    final data = jsonDecode(saved);
    if (data is! Map ||
        data['v'] != cartStorageVersion ||
        data['items'] is! List) {
      return const [];
    }
    final result = <CartItem>[];
    final seen = <String>{};
    for (final raw in data['items'] as List) {
      if (result.length >= maxCartLines) break;
      try {
        final item = CartItem.fromJson(Map<String, dynamic>.from(raw as Map));
        final price = item.unitPrice;
        final valid =
            item.itemId.isNotEmpty &&
            item.name.isNotEmpty &&
            (price == null || (price.isFinite && price >= 0)) &&
            seen.add(item.key);
        if (!valid) continue;
        result.add(
          item.copyWith(quantity: item.quantity.clamp(1, maxLineQuantity)),
        );
      } catch (_) {
        // Skip this line only.
      }
    }
    return result;
  } catch (_) {
    return const [];
  }
}
