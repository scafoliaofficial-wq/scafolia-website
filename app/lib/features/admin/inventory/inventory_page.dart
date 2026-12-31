import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/format.dart';
import '../widgets/admin_data_table.dart';
import 'admin_inventory_repository.dart';
import 'admin_item.dart';
import 'restock_dialog.dart';
import 'stock_history_drawer.dart';

/// Which items the inventory list shows.
enum StockFilter {
  all('All'),
  low('Low stock'),
  out('Out of stock');

  const StockFilter(this.label);
  final String label;

  bool matches(AdminItem i) => switch (this) {
    StockFilter.all => true,
    StockFilter.low => i.stockLevel == StockLevel.low,
    StockFilter.out => i.stockLevel == StockLevel.out,
  };
}

/// `/admin/inventory`: every item, including unpublished drafts, with raw stock.
class InventoryPage extends ConsumerStatefulWidget {
  const InventoryPage({super.key});

  @override
  ConsumerState<InventoryPage> createState() => _InventoryPageState();
}

class _InventoryPageState extends ConsumerState<InventoryPage> {
  StockFilter _filter = StockFilter.all;

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(adminItemsProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final all = items.value;
    final shown = all?.where(_filter.matches).toList();

    final columns = <AdminColumn<AdminItem>>[
      AdminColumn(
        label: 'Name',
        sortValue: (i) => i.name.toLowerCase(),
        cell: (i) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(i.name),
            if ((i.sku ?? '').isNotEmpty)
              Text(i.sku!, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
      AdminColumn(
        label: 'Category',
        sortValue: (i) => i.categoryName?.toLowerCase(),
        cell: (i) => Text(i.categoryName ?? '-'),
      ),
      AdminColumn(
        label: 'Type',
        sortValue: (i) => i.kind,
        cell: (i) => Text(i.kindLabel),
      ),
      AdminColumn(
        label: 'Price',
        numeric: true,
        // Price on request sorts after real prices.
        sortValue: (i) => i.priceOnRequest ? null : i.basePrice,
        cell: (i) =>
            Text(priceLabel(i.basePrice, priceOnRequest: i.priceOnRequest)),
      ),
      AdminColumn(
        label: 'Stock',
        numeric: true,
        sortValue: (i) => i.stockQuantity,
        cell: (i) {
          final level = i.stockLevel;
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (level != StockLevel.ok) ...[
                Chip(
                  key: Key('level-${i.id}'),
                  label: Text(level.label),
                  visualDensity: VisualDensity.compact,
                  backgroundColor: level == StockLevel.out
                      ? scheme.errorContainer
                      : scheme.tertiaryContainer,
                  labelStyle: TextStyle(
                    color: level == StockLevel.out
                        ? scheme.onErrorContainer
                        : scheme.onTertiaryContainer,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Text('${i.stockQuantity}', key: Key('stock-${i.id}')),
            ],
          );
        },
      ),
      AdminColumn(
        label: 'Variants',
        numeric: true,
        sortValue: (i) => i.variantCount,
        cell: (i) => Text(
          i.variantCount == 0
              ? '-'
              : '${i.variantCount} (${i.variantStockTotal} in stock)',
        ),
      ),
      AdminColumn(
        label: '',
        cell: (i) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              key: Key('restock-${i.id}'),
              tooltip: 'Restock',
              icon: const Icon(Icons.add_box_outlined),
              onPressed: () async {
                final added = await showRestockDialog(context, i);
                if (added && context.mounted) {
                  ScaffoldMessenger.maybeOf(context)
                    ?..hideCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(content: Text('Stock added to ${i.name}.')),
                    );
                }
              },
            ),
            IconButton(
              key: Key('history-${i.id}'),
              tooltip: 'Stock history',
              icon: const Icon(Icons.history),
              onPressed: () => showStockHistory(context, i),
            ),
          ],
        ),
      ),
      AdminColumn(
        label: 'Status',
        sortValue: (i) => i.isPublished ? 1 : 0,
        cell: (i) => Chip(
          label: Text(i.isPublished ? 'Published' : 'Draft'),
          visualDensity: VisualDensity.compact,
        ),
      ),
    ];

    return Padding(
      padding: const EdgeInsets.all(16),
      child: AdminDataTable<AdminItem>(
        minTableWidth: 1040,
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Wraps: the buttons do not fit beside each other on a phone.
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Text(
                    'Inventory',
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
                FilledButton.icon(
                  key: const Key('add-item'),
                  onPressed: () => context.go('/admin/inventory/new'),
                  icon: const Icon(Icons.add),
                  label: const Text('Add item'),
                ),
                TextButton.icon(
                  key: const Key('open-forecast'),
                  onPressed: () => context.go('/admin/inventory/forecast'),
                  icon: const Icon(Icons.trending_up),
                  label: const Text('Forecast'),
                ),
                TextButton.icon(
                  key: const Key('manage-categories'),
                  onPressed: () => context.go('/admin/inventory/categories'),
                  icon: const Icon(Icons.category_outlined),
                  label: const Text('Categories'),
                ),
                IconButton(
                  tooltip: 'Refresh',
                  icon: const Icon(Icons.refresh),
                  onPressed: () => ref.invalidate(adminItemsProvider),
                ),
              ],
            ),
            if (all != null) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final f in StockFilter.values)
                    ChoiceChip(
                      key: Key('filter-${f.name}'),
                      label: Text(
                        '${f.label} (${all.where(f.matches).length})',
                      ),
                      selected: _filter == f,
                      onSelected: (_) => setState(() => _filter = f),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 8),
          ],
        ),
        columns: columns,
        rows: shown,
        isLoading: items.isLoading && !items.hasValue,
        error: items.hasError && !items.hasValue ? items.error : null,
        onRetry: () => ref.invalidate(adminItemsProvider),
        emptyMessage: _filter == StockFilter.all
            ? 'No items yet.'
            : 'No items match this filter.',
        initialSortColumn: 0,
        onRowTap: (i) => context.go('/admin/inventory/${i.id}'),
      ),
    );
  }
}
