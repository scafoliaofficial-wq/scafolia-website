import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'catalog_models.dart';
import 'catalog_repository.dart';

/// All categories, in display order. Cached while anything is listening.
final categoriesProvider = FutureProvider<List<Category>>(
  (ref) => ref.watch(catalogRepositoryProvider).categories(),
);

/// Items matching [CatalogFilter]. Auto-disposed so abandoned search terms
/// do not pile up in memory; [CatalogFilter] has value equality, so the same
/// filter reuses one request.
final itemsProvider = FutureProvider.autoDispose
    .family<List<CatalogItem>, CatalogFilter>(
      (ref, filter) => ref.watch(catalogRepositoryProvider).items(filter),
    );

/// One item (looked up by UUID or slug) with variants and images.
/// Resolves to null when it does not exist or is unpublished.
final itemDetailProvider = FutureProvider.autoDispose
    .family<ItemDetail?, String>(
      (ref, idOrSlug) =>
          ref.watch(catalogRepositoryProvider).itemDetail(idOrSlug),
    );

/// Items with their main image path, for the catalog grid.
final listingProvider = FutureProvider.autoDispose
    .family<List<CatalogListEntry>, CatalogFilter>(
      (ref, filter) => ref.watch(catalogRepositoryProvider).listing(filter),
    );

/// Newest items for the home page.
final featuredProvider = FutureProvider<List<CatalogListEntry>>(
  (ref) => ref.watch(catalogRepositoryProvider).featured(),
);
