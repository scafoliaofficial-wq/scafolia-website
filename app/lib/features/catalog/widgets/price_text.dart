import 'package:material_ui/material_ui.dart';

import '../../../core/format.dart';
import '../catalog_models.dart';

/// The text to show for an item's price.
///
/// - Item marked price-on-request -> "Price on Request".
/// - No variants -> the item's own price.
/// - Variants -> their price when all agree, "From ₹X" when they differ (or
///   some are price-on-request), and the item's own price when no variant has
///   a numeric price.
String itemPriceLabel(CatalogItem item, [List<Variant> variants = const []]) {
  if (item.priceOnRequest) return priceOnRequestLabel;
  if (variants.isEmpty) return priceLabel(item.basePrice);

  final priced = variants
      .where((v) => !v.priceOnRequest && v.price != null)
      .map((v) => v.price!)
      .toList();
  if (priced.isEmpty) return priceLabel(item.basePrice);

  final lowest = priced.reduce((a, b) => a < b ? a : b);
  final allSame =
      priced.length == variants.length && priced.every((p) => p == lowest);
  return priceLabel(lowest, from: !allSame);
}

/// Price for an item card or detail header. Pass [variants] when known.
class PriceText extends StatelessWidget {
  const PriceText({
    super.key,
    required this.item,
    this.variants = const [],
    this.style,
  });

  final CatalogItem item;
  final List<Variant> variants;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final label = itemPriceLabel(item, variants);
    final base = style ?? Theme.of(context).textTheme.titleMedium;
    // "Price on Request" is plain text, not a figure, so it is not bolded.
    final isRequest = label == priceOnRequestLabel;
    return Text(
      label,
      style: base?.copyWith(
        fontWeight: isRequest ? FontWeight.w500 : FontWeight.w700,
      ),
    );
  }
}
