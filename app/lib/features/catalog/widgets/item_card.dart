import 'package:material_ui/material_ui.dart';

import '../../../shared/app_network_image.dart';
import '../catalog_models.dart';
import 'price_text.dart';
import 'stock_badge.dart';
import 'trust_badge_chip.dart';
import '../../../shared/sample_label.dart';

/// Catalog grid tile: image, name, trust badges, price and stock status.
///
/// [imageUrl] is the item's primary image (null shows the placeholder).
/// [variants], when known, make the price read "From ₹X".
class ItemCard extends StatelessWidget {
  const ItemCard({
    super.key,
    required this.item,
    this.imageUrl,
    this.variants = const [],
    this.onTap,
  });

  final CatalogItem item;
  final String? imageUrl;
  final List<Variant> variants;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final soldOut = item.stockStatus == StockStatus.outOfStock;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 4 / 3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Opacity(
                    opacity: soldOut ? 0.6 : 1,
                    child: AppNetworkImage(
                      url: imageUrl,
                      semanticLabel: item.name,
                    ),
                  ),
                  if (item.isSample)
                    const Positioned(
                      left: 8,
                      top: 8,
                      child: SampleLabel(text: 'Sample product', onDark: true),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (item.badges.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    TrustBadgeRow(badges: item.badges),
                  ],
                  const SizedBox(height: 8),
                  PriceText(item: item, variants: variants),
                  const SizedBox(height: 8),
                  StockBadge(status: item.stockStatus),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
