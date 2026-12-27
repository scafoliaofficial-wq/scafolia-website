import 'package:material_ui/material_ui.dart';

import '../../../core/format.dart';
import '../catalog_models.dart';
import '../../../core/text/site_text.dart';

/// The variant to pre-select: the first one that can be bought, else the first.
Variant? defaultVariant(List<Variant> variants) {
  if (variants.isEmpty) return null;
  return variants.firstWhere(
    (v) => v.stockStatus != StockStatus.outOfStock,
    orElse: () => variants.first,
  );
}

/// Price text for one chosen variant. A variant with no price of its own uses
/// the item's price; "price on request" on either one wins over any number.
String variantPriceLabel(CatalogItem item, Variant variant) {
  if (item.priceOnRequest || variant.priceOnRequest) return priceOnRequestLabel;
  return priceLabel(variant.price ?? item.basePrice);
}

/// Size/pack chips ("2 in", "3.5 in", "Pair"). Sold-out sizes can still be
/// selected (so the visitor sees they are sold out) but are marked.
class VariantSelector extends StatelessWidget {
  const VariantSelector({
    super.key,
    required this.variants,
    required this.selectedId,
    required this.onSelected,
  });

  final List<Variant> variants;
  final String? selectedId;
  final ValueChanged<Variant> onSelected;

  @override
  Widget build(BuildContext context) {
    if (variants.isEmpty) return const SizedBox.shrink();
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(tx('item.choose_size'), style: textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final v in variants)
              ChoiceChip(
                label: Text(
                  v.stockStatus == StockStatus.outOfStock
                      ? tx('item.size_sold_out', {'size': v.label})
                      : v.label,
                ),
                selected: v.id == selectedId,
                onSelected: (_) => onSelected(v),
              ),
          ],
        ),
      ],
    );
  }
}
