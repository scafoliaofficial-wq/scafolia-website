import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// A list whose rows are put in order by dragging their handle, with a finger
/// or a mouse. With a keyboard, focus the handle and press the arrow keys.
class AdminReorderList<T> extends StatefulWidget {
  const AdminReorderList({
    super.key,
    required this.items,
    required this.keyOf,
    required this.itemBuilder,
    required this.onMove,
    this.embedded = false,
    this.gap = 8,
  });

  final List<T> items;

  /// Must be different for every row.
  final Key Function(T item) keyOf;

  /// Builds a row that includes the drag handle it is given.
  final Widget Function(BuildContext context, T item, Widget handle)
  itemBuilder;

  /// Saves the move of a row to a new place. Null while nothing may move.
  final void Function(int from, int to)? onMove;

  /// True inside a page that already scrolls.
  final bool embedded;
  final double gap;

  @override
  State<AdminReorderList<T>> createState() => _AdminReorderListState<T>();
}

class _AdminReorderListState<T> extends State<AdminReorderList<T>> {
  /// Shows a dropped row in its new place at once, until the saved order has
  /// been loaded again (or the old one, if saving failed).
  late List<T> _items = widget.items;

  @override
  void didUpdateWidget(AdminReorderList<T> old) {
    super.didUpdateWidget(old);
    if (!identical(old.items, widget.items)) _items = widget.items;
  }

  void _move(int from, int to) {
    final save = widget.onMove;
    if (save == null || from == to || to < 0 || to >= _items.length) return;
    setState(() {
      _items = [..._items];
      _items.insert(to, _items.removeAt(from));
    });
    save(from, to);
  }

  @override
  Widget build(BuildContext context) {
    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      shrinkWrap: widget.embedded,
      physics: widget.embedded ? const NeverScrollableScrollPhysics() : null,
      itemCount: _items.length,
      onReorderItem: _move,
      proxyDecorator: (child, _, animation) => FadeTransition(
        opacity: Tween<double>(begin: 1, end: 0.85).animate(animation),
        child: Material(type: MaterialType.transparency, child: child),
      ),
      itemBuilder: (context, i) => Padding(
        key: widget.keyOf(_items[i]),
        padding: EdgeInsets.only(bottom: widget.gap),
        child: widget.itemBuilder(
          context,
          _items[i],
          _Handle(
            index: i,
            enabled: widget.onMove != null && _items.length > 1,
            onMoveBy: (by) => _move(i, i + by),
          ),
        ),
      ),
    );
  }
}

class _Handle extends StatelessWidget {
  const _Handle({
    required this.index,
    required this.enabled,
    required this.onMoveBy,
  });

  final int index;
  final bool enabled;
  final ValueChanged<int> onMoveBy;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      container: true,
      label: 'Drag to change position',
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowUp): () => onMoveBy(-1),
          const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
              onMoveBy(1),
        },
        child: Focus(
          canRequestFocus: enabled,
          child: Builder(
            builder: (context) => ReorderableDragStartListener(
              index: index,
              enabled: enabled,
              child: MouseRegion(
                cursor: enabled
                    ? SystemMouseCursors.grab
                    : SystemMouseCursors.basic,
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Focus.of(context).hasPrimaryFocus
                        ? scheme.primary.withValues(alpha: 0.2)
                        : null,
                  ),
                  child: Icon(
                    Icons.drag_indicator,
                    color: scheme.onSurfaceVariant.withValues(
                      alpha: enabled ? 1 : 0.38,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
