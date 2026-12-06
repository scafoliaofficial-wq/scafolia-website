import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/state_views.dart';
import 'admin_inventory_repository.dart';
import 'admin_item.dart';
import 'stock_movement.dart';

/// Slides a panel in from the right showing the stock history of [item].
Future<void> showStockHistory(BuildContext context, AdminItem item) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close stock history',
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (context, _, _) => Align(
      alignment: Alignment.centerRight,
      child: SizedBox(
        width: MediaQuery.sizeOf(context).width < 480 ? double.infinity : 420,
        height: double.infinity,
        child: StockHistoryPanel(item: item),
      ),
    ),
    transitionBuilder: (context, animation, _, child) => SlideTransition(
      position: Tween(
        begin: const Offset(1, 0),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOut)),
      child: child,
    ),
  );
}

/// Newest-first list of stock changes for one item (and its variants).
class StockHistoryPanel extends ConsumerWidget {
  const StockHistoryPanel({super.key, required this.item});

  final AdminItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final moves = ref.watch(stockMovementsProvider(item.id));
    final theme = Theme.of(context);
    return Material(
      elevation: 8,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Stock history',
                          style: theme.textTheme.titleLarge,
                        ),
                        Text(item.name, style: theme.textTheme.bodyMedium),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: moves.when(
                loading: () => const LoadingView(),
                error: (_, _) => ErrorView(
                  message: 'Could not load the history.',
                  onRetry: () =>
                      ref.invalidate(stockMovementsProvider(item.id)),
                ),
                data: (list) => list.isEmpty
                    ? const EmptyView(
                        message: 'No stock changes recorded yet.',
                        icon: Icons.history,
                      )
                    : ListView.separated(
                        itemCount: list.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, i) => _MovementTile(list[i]),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MovementTile extends StatelessWidget {
  const _MovementTile(this.m);
  final StockMovement m;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final added = m.delta > 0;
    final when = DateFormat('d MMM y, h:mm a').format(m.createdAt);
    final parts = [
      m.reason.label,
      if (m.variantLabel != null) m.variantLabel!,
      if (m.orderId != null)
        'Order ${m.orderId!.substring(0, m.orderId!.length < 8 ? m.orderId!.length : 8)}',
    ];
    return ListTile(
      leading: Icon(
        added ? Icons.arrow_circle_up : Icons.arrow_circle_down,
        color: added ? scheme.primary : scheme.error,
      ),
      title: Text(parts.join(' · ')),
      subtitle: Text(when),
      trailing: Text(
        m.deltaText,
        key: Key('delta-${m.id}'),
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(color: added ? scheme.primary : scheme.error),
      ),
    );
  }
}
