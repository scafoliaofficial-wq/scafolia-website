import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/media/media_url.dart';
import '../../core/responsive.dart';
import '../../core/seo/page_meta.dart';
import '../../shared/motion.dart';
import '../../shared/state_views.dart';
import '../site/page_layout.dart';
import 'catalog_models.dart';
import 'catalog_page.dart' show itemGridDelegate;
import 'catalog_providers.dart';
import 'catalog_repository.dart';
import 'widgets/image_carousel.dart';
import 'widgets/item_card.dart';
import 'widgets/price_text.dart';
import 'widgets/stock_badge.dart';
import 'widgets/trust_badge_chip.dart';
import 'widgets/variant_selector.dart';
import '../../shared/sample_label.dart';
import '../../core/text/site_text.dart';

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
        message: tx('item.error'),
        onRetry: () => ref.invalidate(itemDetailProvider(idOrSlug)),
      ),
      data: (d) {
        if (d == null) {
          return EmptyView(
            message: tx('item.missing'),
            icon: Icons.search_off,
            action: FilledButton(
              onPressed: () => context.go('/catalog'),
              child: Text(tx('item.missing_button')),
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

    return PublicPage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextButton.icon(
            onPressed: () => context.go('/catalog'),
            icon: const Icon(Icons.arrow_back),
            label: Text(tx('item.back')),
          ),
          const SizedBox(height: 12),
          if (context.isMobile)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [gallery, const SizedBox(height: 24), info],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 6, child: gallery),
                SizedBox(width: context.isDesktop ? 56 : 32),
                Expanded(flex: 5, child: info),
              ],
            ),
          _Related(item: item),
        ],
      ),
    );
  }
}

/// Other items from the same category. Hidden when there are none, or if they
/// fail to load.
class _Related extends ConsumerWidget {
  const _Related({required this.item});
  final CatalogItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoryId = item.categoryId;
    if (categoryId == null) return const SizedBox.shrink();
    final filter = CatalogFilter(categoryId: categoryId);
    final all = ref.watch(listingProvider(filter)).value ?? const [];
    final others = all.where((e) => e.item.id != item.id).take(4).toList();
    if (others.isEmpty) return const SizedBox.shrink();
    final mediaUrl = ref.watch(mediaUrlProvider);
    return Padding(
      padding: const EdgeInsets.only(top: 88),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeading(
            eyebrow: tx('item.related_eyebrow'),
            title: tx('item.related_title'),
            trailing: ArrowLink(
              label: tx('item.related_link'),
              onPressed: () => context.go('/catalog'),
            ),
          ),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            gridDelegate: itemGridDelegate,
            itemCount: others.length,
            itemBuilder: (context, i) {
              final e = others[i];
              return ItemCard(
                item: e.item,
                variants: e.variants,
                imageUrl: e.imagePath == null ? null : mediaUrl(e.imagePath!),
                onTap: () => context.go('/catalog/${e.item.slug}'),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Info extends ConsumerStatefulWidget {
  const _Info({required this.detail});

  final ItemDetail detail;

  @override
  ConsumerState<_Info> createState() => _InfoState();
}

class _InfoState extends ConsumerState<_Info> {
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
    // Prices use the sans: the display serif has no rupee sign.
    final priceStyle = textTheme.titleLarge?.copyWith(
      fontSize: 26,
      color: Theme.of(context).colorScheme.primary,
    );
    final description = item.description?.trim() ?? '';
    String? category;
    for (final c in ref.watch(categoriesProvider).value ?? const <Category>[]) {
      if (c.id == item.categoryId) category = c.name;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (item.isSample) ...[
          SampleLabel(text: tx('sample.product_detail')),
          const SizedBox(height: 8),
        ],
        Text(
          item.name,
          style: context.isMobile
              ? textTheme.headlineLarge
              : textTheme.displaySmall,
        ),
        const SizedBox(height: 12),
        if (item.badges.isNotEmpty) ...[
          TrustBadgeRow(badges: item.badges),
          const SizedBox(height: 12),
        ],
        if (selected != null)
          Text(
            variantPriceLabel(item, selected),
            style: priceStyle?.copyWith(fontWeight: FontWeight.w700),
          )
        else
          PriceText(item: item, variants: detail.variants, style: priceStyle),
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
        if (description.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(tx('item.about'), style: textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(description, style: textTheme.bodyLarge?.copyWith(height: 1.6)),
        ],
        const SizedBox(height: 24),
        Text(tx('item.details'), style: textTheme.titleMedium),
        const SizedBox(height: 8),
        SpecsTable(rows: specRows(item, category: category)),
      ],
    );
  }
}

/// Label/value pairs for the details table. Blank values are left out.
/// [category] is the shop's own name for the kind of item ("Aquatic Plants");
/// without it, the broad type is shown.
List<(String, String)> specRows(CatalogItem item, {String? category}) {
  final rows = <(String, String)>[
    if (category != null)
      (tx('item.category'), category)
    else
      (
        tx('item.type'),
        item.kind == ItemKind.livestock
            ? tx('item.type_livestock')
            : tx('item.type_supplies'),
      ),
    if ((item.packSpec ?? '').trim().isNotEmpty)
      (tx('item.pack_size'), item.packSpec!.trim()),
    if ((item.sku ?? '').trim().isNotEmpty) (tx('item.sku'), item.sku!.trim()),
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
