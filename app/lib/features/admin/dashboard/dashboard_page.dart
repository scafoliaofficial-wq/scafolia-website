import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/responsive.dart';
import 'dashboard_repository.dart';

/// `/admin`: four numbers that say what needs attention today.
class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stock = ref.watch(stockCountsProvider);
    final leads = ref.watch(leadsTodayProvider);
    final reviews = ref.watch(pendingReviewsProvider);
    final orders = ref.watch(ordersThisWeekProvider);
    final columns = context.responsive(mobile: 1, tablet: 2, desktop: 4);

    final cards = <Widget>[
      KpiCard(
        key: const Key('kpi-stock'),
        title: 'Low on stock',
        icon: Icons.inventory_2_outlined,
        value: stock.whenData((s) => '${s.low + s.out}'),
        detail: stock
            .whenData((s) => s.out == 0 ? null : '${s.out} out of stock')
            .value,
        highlight: (stock.value?.low ?? 0) + (stock.value?.out ?? 0) > 0,
        onTap: () => context.go('/admin/inventory'),
        onRetry: () => ref.invalidate(stockCountsProvider),
      ),
      KpiCard(
        key: const Key('kpi-leads'),
        title: 'Leads today',
        icon: Icons.contact_phone_outlined,
        value: leads.whenData((n) => '$n'),
        onTap: () => context.go('/admin/leads'),
        onRetry: () => ref.invalidate(leadsTodayProvider),
      ),
      KpiCard(
        key: const Key('kpi-reviews'),
        title: 'Pending reviews',
        icon: Icons.star_outline,
        value: reviews.whenData((n) => '$n'),
        highlight: (reviews.value ?? 0) > 0,
        onTap: () => context.go('/admin/reviews'),
        onRetry: () => ref.invalidate(pendingReviewsProvider),
      ),
      KpiCard(
        key: const Key('kpi-orders'),
        title: 'Orders this week',
        icon: Icons.receipt_long_outlined,
        value: orders.whenData((n) => '$n'),
        onTap: () => context.go('/admin/orders'),
        onRetry: () => ref.invalidate(ordersThisWeekProvider),
      ),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Dashboard',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              IconButton(
                tooltip: 'Refresh',
                icon: const Icon(Icons.refresh),
                onPressed: () {
                  ref.invalidate(stockCountsProvider);
                  ref.invalidate(leadsTodayProvider);
                  ref.invalidate(pendingReviewsProvider);
                  ref.invalidate(ordersThisWeekProvider);
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, c) {
              const gap = 16.0;
              final width = (c.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final card in cards) SizedBox(width: width, child: card),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// A big number with a title. Shows a spinner while loading and a retry hint
/// if it could not be loaded; tapping otherwise opens the related page.
class KpiCard extends StatelessWidget {
  const KpiCard({
    super.key,
    required this.title,
    required this.icon,
    required this.value,
    required this.onTap,
    required this.onRetry,
    this.detail,
    this.highlight = false,
  });

  final String title;
  final IconData icon;
  final AsyncValue<String> value;
  final VoidCallback onTap;
  final VoidCallback onRetry;

  /// Small line under the number, e.g. "2 out of stock".
  final String? detail;

  /// Tints the card when something needs attention.
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final failed = value.hasError && !value.hasValue;
    return Card(
      color: highlight ? scheme.tertiaryContainer : null,
      child: InkWell(
        onTap: failed ? onRetry : onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(title, style: theme.textTheme.titleSmall),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (failed)
                Row(
                  children: [
                    Icon(Icons.refresh, size: 18, color: scheme.error),
                    const SizedBox(width: 6),
                    Text(
                      'Could not load. Tap to retry.',
                      style: TextStyle(color: scheme.error),
                    ),
                  ],
                )
              else if (value.isLoading && !value.hasValue)
                const SizedBox(
                  height: 36,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              else
                Text(value.value!, style: theme.textTheme.displaySmall),
              if (detail != null && !failed)
                Text(detail!, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}
