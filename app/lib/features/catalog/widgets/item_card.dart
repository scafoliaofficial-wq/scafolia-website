import 'package:material_ui/material_ui.dart';

import '../../../shared/app_network_image.dart';
import '../../../shared/motion.dart';
import '../catalog_models.dart';
import 'price_text.dart';
import 'stock_badge.dart';
import 'trust_badge_chip.dart';
import '../../../shared/sample_label.dart';
import '../../../core/text/site_text.dart';

/// Catalog grid tile: image, name, trust badges, price and stock status.
/// Fills the height it is given, which must be bounded.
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
    final scheme = Theme.of(context).colorScheme;
    final soldOut = item.stockStatus == StockStatus.outOfStock;

    return HoverFocus(
      builder: (context, active) => AnimatedSlide(
        offset: Offset(0, active ? -0.012 : 0),
        duration: Motion.fast,
        curve: Curves.easeOut,
        child: Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: active ? scheme.primary : scheme.outlineVariant,
            ),
          ),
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
                        child: ClipRect(
                          child: AnimatedScale(
                            scale: active ? 1.04 : 1,
                            duration: Motion.medium,
                            curve: Motion.settle,
                            child: AppNetworkImage(
                              url: imageUrl,
                              semanticLabel: item.name,
                            ),
                          ),
                        ),
                      ),
                      if (item.isSample)
                        Positioned(
                          left: 8,
                          top: 8,
                          child: SampleLabel(
                            text: tx('sample.product'),
                            onDark: true,
                          ),
                        ),
                    ],
                  ),
                ),
                // Name and badges at the top, price and stock on the bottom
                // edge, so cards in a row line up whatever they contain.
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            height: 1.25,
                          ),
                        ),
                        if (item.badges.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          TrustBadgeRow(badges: item.badges),
                        ],
                        const SizedBox(height: 10),
                        Expanded(child: _Blurb(item.description)),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              PriceText(
                                item: item,
                                variants: variants,
                                style: textTheme.titleMedium?.copyWith(
                                  color: scheme.primary,
                                ),
                              ),
                              StockBadge(status: item.stockStatus),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The start of the description: up to two lines, or fewer when a long name
/// or many badges leave less room.
class _Blurb extends StatelessWidget {
  const _Blurb(this.text);
  final String? text;

  @override
  Widget build(BuildContext context) {
    final t = text?.trim() ?? '';
    if (t.isEmpty) return const SizedBox.shrink();
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      height: 1.4,
    );
    final line = MediaQuery.textScalerOf(context).scale(12) * 1.4;
    return LayoutBuilder(
      builder: (context, c) {
        final lines = (c.maxHeight / line).floor().clamp(0, 2);
        if (lines == 0) return const SizedBox.shrink();
        return Text(
          t,
          maxLines: lines,
          overflow: TextOverflow.ellipsis,
          style: style,
        );
      },
    );
  }
}
