import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/format.dart';
import '../../../shared/state_views.dart';
import '../../../shared/url_opener.dart';
import '../analytics/forecast_repository.dart';
import '../dashboard/dashboard_repository.dart';
import '../inventory/admin_inventory_repository.dart';
import 'order_detail.dart';
import 'orders_repository.dart';
import '../../../core/touch_text_menu.dart';

/// `/admin/orders/:id`: the order, its lines, and (for drafts) the
/// "Confirm & Fulfill" button that takes the stock.
class OrderDetailPage extends ConsumerWidget {
  const OrderDetailPage({super.key, required this.orderId});
  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(orderDetailProvider(orderId));
    return Material(
      type: MaterialType.transparency,
      child: order.when(
        loading: () => const LoadingView(),
        error: (_, _) => ErrorView(
          message: 'Could not load this order.',
          onRetry: () => ref.invalidate(orderDetailProvider(orderId)),
        ),
        data: (o) => o == null
            ? EmptyView(
                message: 'This order no longer exists.',
                action: FilledButton(
                  onPressed: () => context.go('/admin/orders'),
                  child: const Text('Back to orders'),
                ),
              )
            : _Body(order: o),
      ),
    );
  }
}

class _Body extends ConsumerStatefulWidget {
  const _Body({required this.order});
  final OrderDetail order;

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

class _BodyState extends ConsumerState<_Body> {
  bool _busy = false;
  String? _error;

  Future<void> _fulfil() async {
    if (_busy) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Confirm & fulfill?'),
        content: const Text(
          'This takes the items out of stock and cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('fulfil-confirm'),
            onPressed: () => Navigator.of(c).pop(true),
            child: const Text('Confirm & Fulfill'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final id = widget.order.id;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(ordersRepositoryProvider).confirm(id);
      messenger.showSnackBar(const SnackBar(content: Text('Order fulfilled.')));
    } on OrderException catch (e) {
      _error = e.message;
    } finally {
      // Always reload: stock may have changed, or the order was fulfilled elsewhere.
      ref.invalidate(orderDetailProvider(id));
      ref.invalidate(adminOrdersProvider); // the list shows the status
      // Fulfilling takes stock, so every screen that shows stock is now stale.
      ref.invalidate(adminItemsProvider);
      ref.invalidate(orderableItemsProvider);
      ref.invalidate(stockCountsProvider);
      ref.invalidate(ordersThisWeekProvider);
      ref.invalidate(forecastProvider);
      ref.invalidate(stockMovementsProvider);
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final theme = Theme.of(context);
    final date = DateFormat('d MMM y, h:mm a');
    final shortages = o.canFulfill ? o.shortages : const <StockShortage>[];
    final short = {for (final s in shortages) s.title};
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Back to orders',
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => context.go('/admin/orders'),
                  ),
                  Expanded(
                    child: Text(
                      o.customerName,
                      style: theme.textTheme.headlineSmall,
                    ),
                  ),
                  Chip(
                    key: const Key('order-status'),
                    label: Text(o.status.label),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectableText(
                        contextMenuBuilder: touchTextMenu,
                        'Phone: ${o.phone}',
                      ),
                      Text('Created: ${date.format(o.createdAt)}'),
                      if (o.fulfilledAt != null)
                        Text('Fulfilled: ${date.format(o.fulfilledAt!)}'),
                      if ((o.notes ?? '').trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(o.notes!, key: const Key('order-notes')),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text('Items', style: theme.textTheme.titleMedium),
              Card(
                child: Column(
                  children: [
                    for (final l in o.lines)
                      ListTile(
                        key: Key('order-line-${l.productKey}'),
                        title: Text(l.title),
                        subtitle: Text(
                          '${l.qty} × ${formatInr(l.unitPrice)} = ${formatInr(l.lineTotal)}'
                          '${short.contains(l.title) ? '\nIn stock: ${l.stock}' : ''}',
                          style: short.contains(l.title)
                              ? TextStyle(color: theme.colorScheme.error)
                              : null,
                        ),
                        isThreeLine: short.contains(l.title),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'Total: ${formatInr(o.total)}',
                  key: const Key('order-total'),
                  style: theme.textTheme.titleMedium,
                ),
              ),
              if (shortages.isNotEmpty)
                Card(
                  key: const Key('shortage-warning'),
                  color: theme.colorScheme.errorContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Not enough stock for:',
                          style: TextStyle(
                            color: theme.colorScheme.onErrorContainer,
                          ),
                        ),
                        for (final s in shortages)
                          Text(
                            '• $s',
                            style: TextStyle(
                              color: theme.colorScheme.onErrorContainer,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _error!,
                    key: const Key('fulfil-error'),
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              if (o.status == OrderStatus.fulfilled) ...[
                const SizedBox(height: 16),
                _ReceiptSection(orderId: o.id),
              ],
              if (o.canFulfill) ...[
                const SizedBox(height: 16),
                FilledButton(
                  key: const Key('fulfil'),
                  onPressed: _busy ? null : _fulfil,
                  child: Text(_busy ? 'Fulfilling…' : 'Confirm & Fulfill'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The receipt text with "Send via WhatsApp" and "Copy".
class _ReceiptSection extends ConsumerWidget {
  const _ReceiptSection({required this.orderId});
  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final receipt = ref.watch(receiptProvider(orderId));
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Receipt', style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        receipt.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (_, _) => SizedBox(
            height: 240,
            child: ErrorView(
              message: 'Could not load the receipt.',
              onRetry: () => ref.invalidate(receiptProvider(orderId)),
            ),
          ),
          data: (r) {
            final uri = r.whatsappUri;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: SelectableText(
                      contextMenuBuilder: touchTextMenu,
                      r.text,
                      key: const Key('receipt-text'),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      key: const Key('receipt-whatsapp'),
                      icon: const Icon(Icons.chat),
                      label: const Text('Send via WhatsApp'),
                      onPressed: uri == null
                          ? null
                          : () async {
                              final messenger = ScaffoldMessenger.of(context);
                              final ok = await ref.read(urlOpenerProvider)(uri);
                              if (!ok) {
                                messenger.showSnackBar(
                                  const SnackBar(
                                    content: Text('Could not open WhatsApp.'),
                                  ),
                                );
                              }
                            },
                    ),
                    OutlinedButton.icon(
                      key: const Key('receipt-copy'),
                      icon: const Icon(Icons.copy),
                      label: const Text('Copy'),
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        await Clipboard.setData(ClipboardData(text: r.text));
                        messenger.showSnackBar(
                          const SnackBar(content: Text('Receipt copied.')),
                        );
                      },
                    ),
                  ],
                ),
                if (uri == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'The customer phone is not a usable WhatsApp number. Copy the receipt instead.',
                      key: const Key('receipt-no-whatsapp'),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
