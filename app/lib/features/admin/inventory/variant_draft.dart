import 'item_draft.dart';

/// One size / pack option of an item (e.g. "2 in", "Pair") as edited by the admin.
class VariantDraft {
  const VariantDraft({
    this.id,
    required this.label,
    this.sizeClass = '',
    this.price,
    this.priceOnRequest = false,
    this.stockQuantity = 0,
    this.isPublished = true,
  });

  factory VariantDraft.fromRow(Map<String, dynamic> j) => VariantDraft(
    id: j['id'] as String?,
    label: j['label'] as String,
    sizeClass: (j['size_class'] as String?) ?? '',
    price: (j['price'] as num?)?.toDouble(),
    priceOnRequest: (j['price_on_request'] as bool?) ?? false,
    stockQuantity: (j['stock_quantity'] as num?)?.toInt() ?? 0,
    isPublished: (j['is_published'] as bool?) ?? true,
  );

  /// Null until the variant has been saved.
  final String? id;
  final String label;
  final String sizeClass;
  final double? price;
  final bool priceOnRequest;
  final int stockQuantity;
  final bool isPublished;

  bool get isNew => id == null;

  /// Row for `catalog_variants`. [sortOrder] is the position in the list.
  /// Stock is only sent for new variants; existing stock changes through
  /// restock and sales so the history stays true.
  Map<String, dynamic> toRow(String itemId, int sortOrder) => {
    if (id != null) 'id': id,
    'item_id': itemId,
    'label': label.trim(),
    'size_class': sizeClass.trim().isEmpty ? null : sizeClass.trim(),
    'price': priceOnRequest ? null : price,
    'price_on_request': priceOnRequest,
    'sort_order': sortOrder,
    'is_published': isPublished,
    if (id == null) 'stock_quantity': stockQuantity,
  };
}

String? validateVariantLabel(String? v) {
  final t = (v ?? '').trim();
  if (t.isEmpty) return 'Enter a label';
  if (t.length > 60) return 'Label is too long (max 60)';
  return null;
}

/// Labels must be different so customers can tell options apart.
/// Returns the first repeated label (as typed), or null.
String? firstDuplicateLabel(Iterable<String> labels) {
  final seen = <String>{};
  for (final l in labels) {
    final key = l.trim().toLowerCase();
    if (key.isEmpty) continue;
    if (!seen.add(key)) return l.trim();
  }
  return null;
}

/// Re-export so the editor needs a single import for the shared validators.
String? validateVariantPrice(String? v, {required bool priceOnRequest}) =>
    validatePrice(v, priceOnRequest: priceOnRequest);
