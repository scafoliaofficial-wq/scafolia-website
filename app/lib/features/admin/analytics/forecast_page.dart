import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/admin_data_table.dart';
import 'forecast_repository.dart';
import 'forecast_row.dart';

/// Which rows the forecast shows.
enum ForecastFilter {
  all('All'),
  needsAction('Needs action');

  const ForecastFilter(this.label);
  final String label;

  bool matches(ForecastRow r) => switch (this) {
    ForecastFilter.all => true,
    ForecastFilter.needsAction =>
      r.urgency == Urgency.critical || r.urgency == Urgency.soon,
  };
}

String formatRate(double v) => v == 0 ? '0' : v.toStringAsFixed(2);

String formatDays(double? d) => d == null ? '-' : d.toStringAsFixed(1);

/// `/admin/inventory/forecast`: sales speed, days until stock runs out and how
/// much to reorder, most urgent first.
class ForecastPage extends ConsumerStatefulWidget {
  const ForecastPage({super.key});

  @override
  ConsumerState<ForecastPage> createState() => _ForecastPageState();
}

class _ForecastPageState extends ConsumerState<ForecastPage> {
  ForecastFilter _filter = ForecastFilter.all;

  Color _bg(ColorScheme s, Urgency u) => switch (u) {
    Urgency.critical => s.errorContainer,
    Urgency.soon => s.tertiaryContainer,
    Urgency.ok => s.primaryContainer,
    Urgency.noSales => s.surfaceContainerHighest,
  };

  Color _fg(ColorScheme s, Urgency u) => switch (u) {
    Urgency.critical => s.onErrorContainer,
    Urgency.soon => s.onTertiaryContainer,
    Urgency.ok => s.onPrimaryContainer,
    Urgency.noSales => s.onSurfaceVariant,
  };

  @override
  Widget build(BuildContext context) {
    final forecast = ref.watch(forecastProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final all = forecast.value;
    final shown = all?.where(_filter.matches).toList();

    final columns = <AdminColumn<ForecastRow>>[
      AdminColumn(
        label: 'Item',
        sortValue: (r) => r.label.toLowerCase(),
        cell: (r) => Text(r.label),
      ),
      AdminColumn(
        label: 'Stock',
        numeric: true,
        sortValue: (r) => r.stock,
        cell: (r) => Text('${r.stock}'),
      ),
      AdminColumn(
        label: 'Sold/day (7d)',
        numeric: true,
        sortValue: (r) => r.v7,
        cell: (r) => Text(formatRate(r.v7)),
      ),
      AdminColumn(
        label: 'Sold/day (30d)',
        numeric: true,
        sortValue: (r) => r.v30,
        cell: (r) => Text(formatRate(r.v30)),
      ),
      AdminColumn(
        label: 'Days left',
        numeric: true,
        sortValue: (r) => r.daysUntilStockout, // no sales sorts last
        cell: (r) => Text(
          formatDays(r.daysUntilStockout),
          key: Key('dso-${r.itemId}-${r.variantId}'),
        ),
      ),
      AdminColumn(
        label: 'Lead time',
        numeric: true,
        sortValue: (r) => r.leadTimeDays,
        cell: (r) => Text('${r.leadTimeDays} d'),
      ),
      AdminColumn(
        label: 'Reorder',
        numeric: true,
        sortValue: (r) => r.suggestedRestock,
        cell: (r) => Text(
          '${r.suggestedRestock}',
          style: r.suggestedRestock > 0
              ? const TextStyle(fontWeight: FontWeight.bold)
              : null,
        ),
      ),
      AdminColumn(
        label: 'Urgency',
        sortValue: (r) => r.urgency.rank,
        cell: (r) => Chip(
          key: Key('urgency-${r.itemId}-${r.variantId}'),
          label: Text(r.urgency.label),
          visualDensity: VisualDensity.compact,
          backgroundColor: _bg(scheme, r.urgency),
          labelStyle: TextStyle(color: _fg(scheme, r.urgency)),
        ),
      ),
    ];

    return Padding(
      padding: const EdgeInsets.all(16),
      child: AdminDataTable<ForecastRow>(
        minTableWidth: 1040,
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Back to inventory',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => context.go('/admin/inventory'),
                ),
                Expanded(
                  child: Text(
                    'Stock forecast',
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh',
                  icon: const Icon(Icons.refresh),
                  onPressed: () => ref.invalidate(forecastProvider),
                ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.only(left: 48, bottom: 8),
              child: Text(
                'Based on recent sales (70% last 7 days, 30% last 30 days). '
                '"Reorder" covers the lead time plus the safety buffer.',
              ),
            ),
            if (all != null)
              Wrap(
                spacing: 8,
                children: [
                  for (final f in ForecastFilter.values)
                    ChoiceChip(
                      key: Key('forecast-filter-${f.name}'),
                      label: Text(
                        '${f.label} (${all.where(f.matches).length})',
                      ),
                      selected: _filter == f,
                      onSelected: (_) => setState(() => _filter = f),
                    ),
                ],
              ),
            const SizedBox(height: 8),
          ],
        ),
        columns: columns,
        rows: shown,
        isLoading: forecast.isLoading && !forecast.hasValue,
        error: forecast.hasError && !forecast.hasValue ? forecast.error : null,
        onRetry: () => ref.invalidate(forecastProvider),
        emptyMessage: _filter == ForecastFilter.all
            ? 'Nothing to forecast yet.'
            : 'Nothing needs action right now.',
        initialSortColumn: 7, // urgency, most urgent first
      ),
    );
  }
}
