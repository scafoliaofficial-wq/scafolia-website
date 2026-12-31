import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/admin_data_table.dart';
import 'lead.dart';
import 'leads_repository.dart';
import '../../../core/touch_text_menu.dart';

/// `/admin/leads`: every inquiry, callback request and old cart order, newest first.
/// Unread leads are bold with a dot.
class LeadsPage extends ConsumerStatefulWidget {
  const LeadsPage({super.key});

  @override
  ConsumerState<LeadsPage> createState() => _LeadsPageState();
}

class _LeadsPageState extends ConsumerState<LeadsPage> {
  LeadStatus? _status; // null = all statuses
  bool _unreadOnly = false;
  bool _visitorsOnly = false;

  bool _matches(Lead l) =>
      (_status == null || l.status == _status) &&
      (!_unreadOnly || l.isUnread) &&
      (!_visitorsOnly || l.source == LeadSource.visitor);

  @override
  Widget build(BuildContext context) {
    final leads = ref.watch(adminLeadsProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final all = leads.value;
    final shown = all?.where(_matches).toList();
    final dateFormat = DateFormat('d MMM, h:mm a');

    final columns = <AdminColumn<Lead>>[
      AdminColumn(
        label: 'Name',
        sortValue: (l) => l.name.toLowerCase(),
        cell: (l) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (l.isUnread)
              Container(
                key: Key('unread-${l.id}'),
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(right: 8),
                decoration: BoxDecoration(
                  color: scheme.primary,
                  shape: BoxShape.circle,
                ),
              ),
            Flexible(
              child: Text(
                l.name,
                style: l.isUnread
                    ? const TextStyle(fontWeight: FontWeight.bold)
                    : null,
              ),
            ),
          ],
        ),
      ),
      AdminColumn(
        label: 'Phone',
        cell: (l) => SelectableText(contextMenuBuilder: touchTextMenu, l.phone),
      ),
      AdminColumn(
        label: 'Service',
        sortValue: (l) => l.service,
        cell: (l) => Text(l.service),
      ),
      AdminColumn(
        label: 'Source',
        sortValue: (l) => l.source.label,
        cell: (l) => Text(l.source.label),
      ),
      AdminColumn(
        label: 'Message',
        cell: (l) => ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 260),
          child: Text(
            (l.message ?? '').isEmpty ? '-' : l.message!,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
      AdminColumn(
        label: 'Received',
        sortValue: (l) => l.createdAt,
        cell: (l) => Text(dateFormat.format(l.createdAt)),
      ),
      AdminColumn(
        label: 'Status',
        sortValue: (l) => l.status.index,
        cell: (l) => Chip(
          key: Key('status-${l.id}'),
          label: Text(l.status.label),
          visualDensity: VisualDensity.compact,
        ),
      ),
    ];

    return Padding(
      padding: const EdgeInsets.all(16),
      child: AdminDataTable<Lead>(
        minTableWidth: 1040,
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Leads', style: theme.textTheme.headlineSmall),
                ),
                IconButton(
                  tooltip: 'Refresh',
                  icon: const Icon(Icons.refresh),
                  onPressed: () => ref.invalidate(adminLeadsProvider),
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
                  for (final s in LeadStatus.values)
                    ChoiceChip(
                      key: Key('status-${s.dbValue}'),
                      label: Text(
                        '${s.label} (${all.where((l) => l.status == s).length})',
                      ),
                      selected: _status == s,
                      onSelected: (_) => setState(() => _status = s),
                    ),
                  FilterChip(
                    key: const Key('visitors-only'),
                    label: Text(
                      'Visitors (${all.where((l) => l.source == LeadSource.visitor).length})',
                    ),
                    selected: _visitorsOnly,
                    onSelected: (v) => setState(() => _visitorsOnly = v),
                  ),
                  FilterChip(
                    key: const Key('unread-only'),
                    label: Text(
                      'Unread only (${all.where((l) => l.isUnread).length})',
                    ),
                    selected: _unreadOnly,
                    onSelected: (v) => setState(() => _unreadOnly = v),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
          ],
        ),
        columns: columns,
        rows: shown,
        isLoading: leads.isLoading && !leads.hasValue,
        error: leads.hasError && !leads.hasValue ? leads.error : null,
        onRetry: () => ref.invalidate(adminLeadsProvider),
        emptyMessage: all != null && all.isNotEmpty
            ? 'No leads match these filters.'
            : 'No leads yet. New inquiries will show up here.',
        initialSortColumn: 5, // Received, newest first
        initialSortAscending: false,
        onRowTap: (l) => context.go('/admin/leads/${l.id}'),
      ),
    );
  }
}
