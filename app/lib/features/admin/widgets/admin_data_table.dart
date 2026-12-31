import 'package:material_ui/material_ui.dart';

import '../../../core/responsive.dart';
import '../../../shared/state_views.dart';

/// One column of an [AdminDataTable].
class AdminColumn<T> {
  const AdminColumn({
    required this.label,
    required this.cell,
    this.sortValue,
    this.numeric = false,
  });

  final String label;

  /// Builds the cell for a row.
  final Widget Function(T row) cell;

  /// Value used to sort by this column. Null means the column is not sortable.
  /// Rows whose value is null always go last.
  final Comparable<dynamic>? Function(T row)? sortValue;

  /// Right-aligns the column (numbers, prices).
  final bool numeric;
}

/// Sortable list for admin pages, with loading, error and empty states.
/// A table where there is room for it; otherwise (phones, most tablets) a card
/// per row with everything on it, two side by side on a tablet.
///
/// [header] (title, buttons, filters) scrolls with the rows, so it never
/// squeezes them out on a small screen or above an open keyboard.
///
/// Pass [rows] = null while loading. If [error] is set the error view is shown
/// (with [onRetry]). Sorting happens here, on the rows already loaded.
class AdminDataTable<T> extends StatefulWidget {
  const AdminDataTable({
    super.key,
    required this.columns,
    required this.rows,
    this.isLoading = false,
    this.error,
    this.onRetry,
    this.emptyMessage = 'Nothing here yet.',
    this.emptyAction,
    this.onRowTap,
    this.initialSortColumn,
    this.initialSortAscending = true,
    this.header,
    this.minTableWidth = 600,
    this.cardTitleColumn = 0,
  });

  final List<AdminColumn<T>> columns;
  final List<T>? rows;
  final bool isLoading;
  final Object? error;
  final VoidCallback? onRetry;
  final String emptyMessage;
  final Widget? emptyAction;
  final void Function(T row)? onRowTap;

  /// Index into [columns] to sort by at first (must be sortable).
  final int? initialSortColumn;
  final bool initialSortAscending;
  final Widget? header;

  /// Narrower than this, rows are shown as cards.
  final double minTableWidth;

  /// Index into [columns] of the one that heads each card.
  final int cardTitleColumn;

  @override
  State<AdminDataTable<T>> createState() => _AdminDataTableState<T>();
}

class _AdminDataTableState<T> extends State<AdminDataTable<T>> {
  int? _sortColumn;
  late bool _ascending = widget.initialSortAscending;

  @override
  void initState() {
    super.initState();
    final i = widget.initialSortColumn;
    if (i != null &&
        i >= 0 &&
        i < widget.columns.length &&
        widget.columns[i].sortValue != null) {
      _sortColumn = i;
    }
  }

  List<T> _sorted(List<T> rows) {
    final i = _sortColumn;
    if (i == null || i >= widget.columns.length) return rows;
    final value = widget.columns[i].sortValue;
    if (value == null) return rows;
    // Decorate with the original position so equal values keep their order.
    final indexed = [for (var n = 0; n < rows.length; n++) (n, rows[n])];
    indexed.sort((a, b) {
      final va = value(a.$2);
      final vb = value(b.$2);
      int c;
      if (va == null && vb == null) {
        c = 0;
      } else if (va == null) {
        return 1; // nulls last in both directions
      } else if (vb == null) {
        return -1;
      } else {
        c = Comparable.compare(va, vb);
        if (!_ascending) c = -c;
      }
      return c != 0 ? c : a.$1.compareTo(b.$1);
    });
    return [for (final e in indexed) e.$2];
  }

  Widget _message(Widget view) =>
      SliverToBoxAdapter(child: SizedBox(height: 280, child: view));

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) => CustomScrollView(
        slivers: [
          // Always the first sliver, so a search field in it keeps its focus
          // whatever the rows below turn into.
          SliverToBoxAdapter(child: widget.header),
          ..._content(context, box.maxWidth),
        ],
      ),
    );
  }

  List<Widget> _content(BuildContext context, double width) {
    if (widget.error != null) {
      return [
        _message(
          ErrorView(
            message: 'Could not load the data.',
            onRetry: widget.onRetry,
          ),
        ),
      ];
    }
    final rows = widget.rows;
    if (widget.isLoading || rows == null) {
      return [_message(const LoadingView())];
    }
    if (rows.isEmpty) {
      return [
        _message(
          EmptyView(message: widget.emptyMessage, action: widget.emptyAction),
        ),
      ];
    }
    final sorted = _sorted(rows);
    if (width >= widget.minTableWidth) {
      return [SliverToBoxAdapter(child: _table(sorted, width))];
    }
    final perLine = width >= Breakpoints.tablet ? 2 : 1;
    return [
      SliverToBoxAdapter(child: _sortBar()),
      SliverList.builder(
        itemCount: (sorted.length / perLine).ceil(),
        itemBuilder: (context, line) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var n = line * perLine; n < (line + 1) * perLine; n++)
              Expanded(
                child: n < sorted.length
                    ? _card(context, sorted[n])
                    : const SizedBox.shrink(),
              ),
          ],
        ),
      ),
    ];
  }

  /// Does what tapping a column heading does in the table.
  Widget _sortBar() {
    final sortable = [
      for (var i = 0; i < widget.columns.length; i++)
        if (widget.columns[i].sortValue != null) i,
    ];
    if (sortable.isEmpty) return const SizedBox.shrink();
    return Row(
      children: [
        Expanded(
          child: DropdownButton<int>(
            // Shortens a long choice (enlarged text) instead of overflowing.
            isExpanded: true,
            key: const Key('card-sort'),
            value: _sortColumn,
            hint: const Text('Sort by'),
            underline: const SizedBox.shrink(),
            items: [
              for (final i in sortable)
                DropdownMenuItem(
                  value: i,
                  child: Text(
                    'Sort by ${widget.columns[i].label}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (i) => setState(() => _sortColumn = i),
          ),
        ),
        IconButton(
          tooltip: _ascending ? 'Smallest first' : 'Largest first',
          icon: Icon(_ascending ? Icons.arrow_upward : Icons.arrow_downward),
          onPressed: _sortColumn == null
              ? null
              : () => setState(() => _ascending = !_ascending),
        ),
      ],
    );
  }

  Widget _card(BuildContext context, T row) {
    final theme = Theme.of(context);
    final title = widget.columns[widget.cardTitleColumn];
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onRowTap == null ? null : () => widget.onRowTap!(row),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DefaultTextStyle.merge(
                style: theme.textTheme.titleMedium,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: title.cell(row),
                ),
              ),
              const SizedBox(height: 4),
              for (final c in widget.columns)
                if (c != title && c.label.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Text(
                          c.label,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: c.cell(row),
                          ),
                        ),
                      ],
                    ),
                  ),
              // A column without a heading holds buttons.
              for (final c in widget.columns)
                if (c.label.isEmpty)
                  Align(alignment: Alignment.centerRight, child: c.cell(row)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _table(List<T> sorted, double width) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: ConstrainedBox(
      constraints: BoxConstraints(minWidth: width),
      child: DataTable(
        showCheckboxColumn: false,
        sortColumnIndex: _sortColumn,
        sortAscending: _ascending,
        columns: [
          for (var i = 0; i < widget.columns.length; i++)
            DataColumn(
              label: Text(widget.columns[i].label),
              numeric: widget.columns[i].numeric,
              onSort: widget.columns[i].sortValue == null
                  ? null
                  : (index, ascending) => setState(() {
                      _sortColumn = index;
                      _ascending = ascending;
                    }),
            ),
        ],
        rows: [
          for (final row in sorted)
            DataRow(
              onSelectChanged: widget.onRowTap == null
                  ? null
                  : (_) => widget.onRowTap!(row),
              cells: [for (final c in widget.columns) DataCell(c.cell(row))],
            ),
        ],
      ),
    ),
  );
}
