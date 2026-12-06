import 'package:freezed_annotation/freezed_annotation.dart';

import '../catalog/catalog_models.dart';

part 'cart_item.freezed.dart';
part 'cart_item.g.dart';

/// Most of one line a customer can order online. Larger orders go through a
/// conversation on WhatsApp.
const int maxLineQuantity = 99;

/// One line in the cart. Name and price are copied from the catalog when the
/// item is added, so the cart still reads correctly if the catalog changes
/// (the shop confirms final prices on WhatsApp anyway).
@freezed
abstract class CartItem with _$CartItem {
  const CartItem._();

  const factory CartItem({
    required String itemId,
    String? variantId,
    required String slug,
    required String name,
    String? variantLabel,

    /// Null when the price is "on request" or unknown: shown as TBD and left
    /// out of the subtotal.
    double? unitPrice,
    String? imagePath,
    @Default(1) int quantity,
  }) = _CartItem;

  factory CartItem.fromJson(Map<String, dynamic> json) =>
      _$CartItemFromJson(json);

  /// Snapshot of a catalog item (and the chosen size, if any).
  factory CartItem.from(
    CatalogItem item, {
    Variant? variant,
    String? imagePath,
    int quantity = 1,
  }) {
    final onRequest = item.priceOnRequest || (variant?.priceOnRequest ?? false);
    return CartItem(
      itemId: item.id,
      variantId: variant?.id,
      slug: item.slug,
      name: item.name,
      variantLabel: variant?.label,
      unitPrice: onRequest ? null : (variant?.price ?? item.basePrice),
      imagePath: imagePath,
      quantity: quantity,
    );
  }

  /// Identifies a line: the same fish in the same size is one line.
  String get key => variantId == null ? itemId : '$itemId:$variantId';

  bool get isPriced => unitPrice != null;

  /// Null for price-on-request lines.
  double? get lineTotal => unitPrice == null ? null : unitPrice! * quantity;
}

/// Sum of all priced lines. Lines without a price are not counted; check
/// [hasUnpricedLines] to say the total is not final.
double cartSubtotal(Iterable<CartItem> items) =>
    items.fold(0, (sum, i) => sum + (i.lineTotal ?? 0));

bool hasUnpricedLines(Iterable<CartItem> items) =>
    items.any((i) => !i.isPriced);

/// Number of pieces in the cart (sum of quantities), for the cart badge.
int cartPieceCount(Iterable<CartItem> items) =>
    items.fold(0, (sum, i) => sum + i.quantity);
