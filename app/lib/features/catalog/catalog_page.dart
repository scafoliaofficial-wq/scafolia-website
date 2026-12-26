import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/smooth_scroll.dart';

import '../../core/media/media_url.dart';
import '../../core/responsive.dart';
import '../../shared/state_views.dart';
import '../site/page_layout.dart';
import '../site/site_footer.dart';
import 'catalog_providers.dart';
import 'catalog_repository.dart';
import 'widgets/item_card.dart';

/// How long to wait after the last keystroke before searching.
const searchDebounce = Duration(milliseconds: 350);

/// Grid used for product cards, here and under "You may also like".
const itemGridDelegate = SliverGridDelegateWithMaxCrossAxisExtent(
  maxCrossAxisExtent: 290,
  mainAxisExtent: 376,
  crossAxisSpacing: 16,
  mainAxisSpacing: 16,
);

class CatalogPage extends ConsumerStatefulWidget {
  const CatalogPage({super.key, this.initialCategoryId});

  /// Pre-selects a category chip, e.g. when arriving from a home page tile.
  final String? initialCategoryId;

  @override
  ConsumerState<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends ConsumerState<CatalogPage> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  late String? _categoryId = widget.initialCategoryId;
  String _search = '';

  CatalogFilter get _filter =>
      CatalogFilter(categoryId: _categoryId, search: _search);
  bool get _hasFilters => _categoryId != null || _search.trim().isNotEmpty;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(searchDebounce, () {
      if (mounted) setState(() => _search = value);
    });
    setState(() {}); // refresh the clear button
  }

  void _clearFilters() {
    _debounce?.cancel();
    _searchController.clear();
    setState(() {
      _categoryId = null;
      _search = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider);
    final listing = ref.watch(listingProvider(_filter));
    final mediaUrl = ref.watch(mediaUrlProvider);
    // Same left and right edge as ResponsiveContainer, for the lazy grid.
    final width = MediaQuery.sizeOf(context).width;
    final gutter =
        math.max(0.0, (width - Breakpoints.contentMaxWidth) / 2) +
        context.responsive(mobile: 16.0, tablet: 24.0, desktop: 32.0);

    Widget message(Widget child) =>
        SliverToBoxAdapter(child: SizedBox(height: 320, child: child));

    return SmoothScroll(
      builder: (context, controller) => CustomScrollView(
        controller: controller,
        slivers: [
          const SliverToBoxAdapter(
            child: PageHeader(
              eyebrow: 'Plants, fish & supplies',
              title: 'The catalog',
              image: 'brand/gallery/night-garden.webp',
              intro:
                  'Healthy plants and livestock, hardscape and the equipment '
                  'we use in our own builds.',
            ),
          ),
          SliverToBoxAdapter(
            child: ResponsiveContainer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _searchController,
                    onChanged: _onSearchChanged,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Search plants, fish and supplies',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchController.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _searchController.clear();
                                _debounce?.cancel();
                                setState(() => _search = '');
                              },
                            ),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  // If categories fail to load the chips are simply hidden; the
                  // list still works.
                  if (categories.hasValue &&
                      categories.requireValue.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _chip(
                            'All',
                            _categoryId == null,
                            () => setState(() => _categoryId = null),
                          ),
                          for (final c in categories.requireValue)
                            _chip(
                              c.name,
                              _categoryId == c.id,
                              () => setState(() => _categoryId = c.id),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
          listing.when(
            loading: () => message(const LoadingView()),
            error: (e, st) => message(
              ErrorView(
                message: 'We could not load the catalog. Please try again.',
                onRetry: () => ref.invalidate(listingProvider(_filter)),
              ),
            ),
            data: (entries) => entries.isEmpty
                ? message(
                    EmptyView(
                      message: _hasFilters
                          ? 'No items match your search.'
                          : 'No items in the catalog yet.',
                      icon: Icons.search_off,
                      action: _hasFilters
                          ? OutlinedButton(
                              onPressed: _clearFilters,
                              child: const Text('Clear filters'),
                            )
                          : null,
                    ),
                  )
                : SliverPadding(
                    padding: EdgeInsets.symmetric(horizontal: gutter),
                    sliver: SliverGrid.builder(
                      gridDelegate: itemGridDelegate,
                      itemCount: entries.length,
                      itemBuilder: (context, i) {
                        final e = entries[i];
                        return ItemCard(
                          item: e.item,
                          variants: e.variants,
                          imageUrl: e.imagePath == null
                              ? null
                              : mediaUrl(e.imagePath!),
                          onTap: () => context.go('/catalog/${e.item.slug}'),
                        );
                      },
                    ),
                  ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 72)),
          const SliverToBoxAdapter(child: SiteFooter()),
        ],
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
    ),
  );
}
