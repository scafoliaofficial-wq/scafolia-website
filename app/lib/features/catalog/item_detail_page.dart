import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/media/media_url.dart';
import '../../core/responsive.dart';
import '../../core/seo/page_meta.dart';
import '../../shared/state_views.dart';
import 'catalog_models.dart';
import 'catalog_providers.dart';
import 'catalog_repository.dart';
import '../cart/widgets/add_to_cart_button.dart';
import 'widgets/image_carousel.dart';
import 'widgets/price_text.dart';
import 'widgets/stock_badge.dart';
import 'widgets/trust_badge_chip.dart';
import 'widgets/variant_selector.dart';
import '../../shared/sample_label.dart';

/// `/catalog/:id` where the id may be a UUID or a slug.
class ItemDetailPage extends ConsumerWidget {
  const ItemDetailPage({super.key, required this.idOrSlug});

  final String idOrSlug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(itemDetailProvider(idOrSlug));

    return detail.when(
      loading: () => const LoadingView(),
      error: (e, st) => ErrorView(
        message: 'We could not load this item. Please try again.',
        onRetry: () => ref.invalidate(itemDetailProvider(idOrSlug)),
      ),
      data: (d) {
        if (d == null) {
          return EmptyView(
            message: 'This item is not available any more.',
            icon: Icons.search_off,
            action: FilledButton(
              onPressed: () => context.go('/catalog'),
              child: const Text('Back to catalog'),
            ),
          );
        }
        return PageTitle(
          meta: customMeta(d.item.name, description: d.item.description),
          child: _DetailBody(detail: d),
        );
      },
    );
  }
}

class _DetailBody extends ConsumerWidget {
  const _DetailBody({required this.detail});

  final ItemDetail detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mediaUrl = ref.watch(mediaUrlProvider);
    final item = detail.item;

    final gallery = ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: ImageCarousel(
        fallbackLabel: item.name,
        images: [
          for (final img in detail.images)
            CarouselImage(url: mediaUrl(img.path), alt: img.alt),
        ],
      ),
    );

    final info = _Info(detail: detail);

    return SingleChildScrollView(
      child: ResponsiveContainer(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextButton.icon(
                onPressed: () => context.go('/catalog'),
                icon: const Icon(Icons.arrow_back),
                label: const Text('Catalog'),
              ),
              const SizedBox(height: 8),
              if (context.isMobile)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [gallery, const SizedBox(height: 16), info],
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 5, child: gallery),
                    const SizedBox(width: 32),
                    Expanded(flex: 4, child: info),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Info extends StatefulWidget {
  const _Info({required this.detail});

  final ItemDetail detail;

  @override
  State<_Info> createState() => _InfoState();
}

class _InfoState extends State<_Info> {
  late String? _selectedId = defaultVariant(widget.detail.variants)?.id;

  Variant? get _selected {
    for (final v in widget.detail.variants) {
      if (v.id == _selectedId) return v;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final detail = widget.detail;
    final item = detail.item;
    final selected = _selected;
    final textTheme = Theme.of(context).textTheme;
    final description = item.description?.trim() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (item.isSample) ...[
          const SampleLabel(text: 'Sample product: name, price and stock'),
          const SizedBox(height: 8),
        ],
        Text(
          item.name,
          style: textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        if (item.badges.isNotEmpty) ...[
          TrustBadgeRow(badges: item.badges),
          const SizedBox(height: 12),
        ],
        if (selected != null)
          Text(
            variantPriceLabel(item, selected),
            style: textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          )
        else
          PriceText(
            item: item,
            variants: detail.variants,
            style: textTheme.headlineSmall,
          ),
        const SizedBox(height: 8),
        StockBadge(status: selected?.stockStatus ?? item.stockStatus),
        if (detail.variants.isNotEmpty) ...[
          const SizedBox(height: 16),
          VariantSelector(
            variants: detail.variants,
            selectedId: _selectedId,
            onSelected: (v) => setState(() => _selectedId = v.id),
          ),
        ],
        const SizedBox(height: 16),
        AddToCartButton(
          item: item,
          variant: selected,
          imagePath: detail.primaryImage?.path,
        ),
        if (description.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text('About this item', style: textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(description, style: textTheme.bodyLarge),
        ],
        const SizedBox(height: 24),
        Text('Details', style: textTheme.titleMedium),
        const SizedBox(height: 8),
        SpecsTable(rows: specRows(item)),
      ],
    );
  }
}

/// Label/value pairs for the details table. Blank values are left out.
List<(String, String)> specRows(CatalogItem item) {
  final rows = <(String, String)>[
    (
      'Type',
      item.kind == ItemKind.livestock ? 'Live fish' : 'Supplies & equipment',
    ),
    if ((item.packSpec ?? '').trim().isNotEmpty)
      ('Pack size', item.packSpec!.trim()),
    if ((item.sku ?? '').trim().isNotEmpty) ('SKU', item.sku!.trim()),
  ];
  return rows;
}

class SpecsTable extends StatelessWidget {
  const SpecsTable({super.key, required this.rows});

  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Table(
      columnWidths: const {0: IntrinsicColumnWidth(), 1: FlexColumnWidth()},
      children: [
        for (final (label, value) in rows)
          TableRow(
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 24, top: 4, bottom: 4),
                child: Text(
                  label,
                  style: textTheme.bodyMedium?.copyWith(color: muted),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(value, style: textTheme.bodyMedium),
              ),
            ],
          ),
      ],
    );
  }
}
