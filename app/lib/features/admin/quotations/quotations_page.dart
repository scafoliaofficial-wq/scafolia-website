import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/format.dart';
import '../widgets/admin_data_table.dart';
import 'quotation_models.dart';
import 'quotation_settings_dialog.dart';
import 'quotations_repository.dart';
import '../../../core/touch_text_menu.dart';

/// `/admin/quotations`: every quotation, newest first, with search.
class QuotationsPage extends ConsumerStatefulWidget {
  const QuotationsPage({super.key});

  @override
  ConsumerState<QuotationsPage> createState() => _QuotationsPageState();
}

class _QuotationsPageState extends ConsumerState<QuotationsPage> {
  String _query = '';
  QuotationStatus? _status; // null = all

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(quotationsProvider);
    final all = data.value;
    final shown = all
        ?.where(
          (q) => (_status == null || q.status == _status) && q.matches(_query),
        )
        .toList();
    final date = DateFormat('d MMM y');

    return Padding(
      padding: const EdgeInsets.all(16),
      child: AdminDataTable<QuotationSummary>(
        minTableWidth: 960,
        cardTitleColumn: 1,
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Quotations',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  key: const Key('new-quotation'),
                  icon: const Icon(Icons.add),
                  label: const Text('New quotation'),
                  onPressed: () => context.go('/admin/quotations/new'),
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.people_outline),
                  label: const Text('Clients'),
                  onPressed: () => context.go('/admin/quotations/clients'),
                ),
                OutlinedButton.icon(
                  key: const Key('quotation-settings'),
                  icon: const Icon(Icons.tune),
                  label: const Text('Address and terms'),
                  onPressed: () => showQuotationSettings(context, ref),
                ),
                IconButton(
                  tooltip: 'Refresh',
                  icon: const Icon(Icons.refresh),
                  onPressed: () => ref.invalidate(quotationsProvider),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              contextMenuBuilder: touchTextMenu,
              key: const Key('quotation-search'),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                labelText: 'Search by client, phone, subject or number',
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
            if (all != null) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: Text('All (${all.length})'),
                    selected: _status == null,
                    onSelected: (_) => setState(() => _status = null),
                  ),
                  for (final s in QuotationStatus.values)
                    ChoiceChip(
                      key: Key('filter-${s.dbValue}'),
                      label: Text(
                        '${s.label} (${all.where((q) => q.status == s).length})',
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
        columns: [
          AdminColumn(
            label: 'No.',
            sortValue: (q) => q.number,
            cell: (q) => Text(quoteNumber(q.number)),
          ),
          AdminColumn(
            label: 'Client',
            sortValue: (q) => q.clientName.toLowerCase(),
            cell: (q) => Text(q.clientName),
          ),
          AdminColumn(
            label: 'Total',
            numeric: true,
            sortValue: (q) => q.total,
            cell: (q) => Text(formatInr(q.total)),
          ),
          AdminColumn(
            label: 'Status',
            sortValue: (q) => q.status.index,
            cell: (q) => Chip(
              label: Text(q.status.label),
              visualDensity: VisualDensity.compact,
            ),
          ),
          AdminColumn(
            label: 'Date',
            sortValue: (q) => q.date,
            cell: (q) => Text(date.format(q.date)),
          ),
          AdminColumn(label: 'Phone', cell: (q) => Text(q.clientPhone)),
          AdminColumn(label: 'Subject', cell: (q) => Text(q.subject)),
        ],
        rows: shown,
        isLoading: data.isLoading && !data.hasValue,
        error: data.hasError && !data.hasValue ? data.error : null,
        onRetry: () => ref.invalidate(quotationsProvider),
        emptyMessage: all != null && all.isNotEmpty
            ? 'No quotations match.'
            : 'No quotations yet. Make one with New quotation.',
        initialSortColumn: 0, // highest number first
        initialSortAscending: false,
        onRowTap: (q) => context.go('/admin/quotations/${q.id}'),
      ),
    );
  }
}
