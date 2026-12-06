import 'package:material_ui/material_ui.dart';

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

/// Sortable table for admin lists, with loading, error and empty states.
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

  @override
  Widget build(BuildContext context) {
    if (widget.error != null) {
      return ErrorView(
        message: 'Could not load the data.',
        onRetry: widget.onRetry,
      );
    }
    final rows = widget.rows;
    if (widget.isLoading || rows == null) return const LoadingView();
    if (rows.isEmpty) {
      return EmptyView(
        message: widget.emptyMessage,
        action: widget.emptyAction,
      );
    }

    final sorted = _sorted(rows);
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: constraints.maxWidth),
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
                      cells: [
                        for (final c in widget.columns) DataCell(c.cell(row)),
                      ],
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
