import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/format.dart';
import '../widgets/admin_data_table.dart';
import 'order_detail.dart';
import 'orders_repository.dart';

/// `/admin/orders`: every order, newest first, with status and total.
class OrdersPage extends ConsumerStatefulWidget {
  const OrdersPage({super.key});

  @override
  ConsumerState<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends ConsumerState<OrdersPage> {
  OrderStatus? _status; // null = all

  @override
  Widget build(BuildContext context) {
    final orders = ref.watch(adminOrdersProvider);
    final theme = Theme.of(context);
    final all = orders.value;
    final shown = all
        ?.where((o) => _status == null || o.status == _status)
        .toList();
    final dateFormat = DateFormat('d MMM y, h:mm a');

    final columns = <AdminColumn<OrderSummary>>[
      AdminColumn(
        label: 'Customer',
        sortValue: (o) => o.customerName.toLowerCase(),
        cell: (o) => Text(o.customerName),
      ),
      AdminColumn(label: 'Phone', cell: (o) => Text(o.phone)),
      AdminColumn(
        label: 'Created',
        sortValue: (o) => o.createdAt,
        cell: (o) => Text(dateFormat.format(o.createdAt)),
      ),
      AdminColumn(
        label: 'Status',
        sortValue: (o) => o.status.index,
        cell: (o) => Chip(
          key: Key('status-${o.id}'),
          label: Text(o.status.label),
          visualDensity: VisualDensity.compact,
        ),
      ),
      AdminColumn(
        label: 'Total',
        numeric: true,
        sortValue: (o) => o.total,
        cell: (o) => Text(formatInr(o.total)),
      ),
    ];

    return Padding(
      padding: const EdgeInsets.all(16),
      child: AdminDataTable<OrderSummary>(
        minTableWidth: 960,
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Orders', style: theme.textTheme.headlineSmall),
                ),
                IconButton(
                  tooltip: 'Refresh',
                  icon: const Icon(Icons.refresh),
                  onPressed: () => ref.invalidate(adminOrdersProvider),
                ),
                FilledButton.icon(
                  key: const Key('new-order'),
                  icon: const Icon(Icons.add),
                  label: const Text('New order'),
                  onPressed: () => context.go('/admin/orders/new'),
                ),
              ],
            ),
            if (all != null) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    key: const Key('status-all'),
                    label: Text('All (${all.length})'),
                    selected: _status == null,
                    onSelected: (_) => setState(() => _status = null),
                  ),
                  for (final s in OrderStatus.values)
                    ChoiceChip(
                      key: Key('status-${s.dbValue}'),
                      label: Text(
                        '${s.label} (${all.where((o) => o.status == s).length})',
                      ),
                      selected: _status == s,
                      onSelected: (_) => setState(() => _status = s),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 8),
          ],
        ),
        columns: columns,
        rows: shown,
        isLoading: orders.isLoading && !orders.hasValue,
        error: orders.hasError && !orders.hasValue ? orders.error : null,
        onRetry: () => ref.invalidate(adminOrdersProvider),
        emptyMessage: all != null && all.isNotEmpty
            ? 'No orders match this filter.'
            : 'No orders yet. Create one with New order.',
        initialSortColumn: 2, // Created, newest first
        initialSortAscending: false,
        onRowTap: (o) => context.go('/admin/orders/${o.id}'),
      ),
    );
  }
}
