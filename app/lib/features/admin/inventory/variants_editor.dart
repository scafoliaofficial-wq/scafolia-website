import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/state_views.dart';
import '../../../shared/paste_cleanup.dart';
import '../widgets/admin_list_tile.dart';
import 'admin_inventory_repository.dart';
import 'item_draft.dart';
import 'variant_draft.dart';
import '../../../core/touch_text_menu.dart';

/// One editable row. Owns its text controllers.
class _Row {
  _Row(VariantDraft d)
    : id = d.id,
      label = TextEditingController(text: d.label),
      size = TextEditingController(text: d.sizeClass),
      price = TextEditingController(
        text: d.price == null ? '' : _fmt(d.price!),
      ),
      stock = TextEditingController(text: '${d.stockQuantity}'),
      priceOnRequest = d.priceOnRequest,
      published = d.isPublished;

  final String? id;
  final TextEditingController label, size, price, stock;
  bool priceOnRequest;
  bool published;

  bool get isNew => id == null;

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  VariantDraft toDraft() => VariantDraft(
    id: id,
    label: label.text,
    sizeClass: size.text,
    price: priceOnRequest || price.text.trim().isEmpty
        ? null
        : double.tryParse(price.text.trim()),
    priceOnRequest: priceOnRequest,
    stockQuantity: int.tryParse(stock.text.trim()) ?? 0,
    isPublished: published,
  );

  void dispose() {
    for (final c in [label, size, price, stock]) {
      c.dispose();
    }
  }
}

/// Add, remove and reorder the size / pack options of a saved item (INV-03).
class VariantsEditor extends ConsumerWidget {
  const VariantsEditor({super.key, required this.itemId});

  final String itemId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final variants = ref.watch(adminVariantsProvider(itemId));
    return variants.when(
      loading: () => const SizedBox(height: 120, child: LoadingView()),
      error: (_, _) => SizedBox(
        height: 240,
        child: ErrorView(
          message: 'Could not load variants.',
          onRetry: () => ref.invalidate(adminVariantsProvider(itemId)),
        ),
      ),
      data: (list) => _VariantsForm(
        key: ValueKey(list.hashCode),
        itemId: itemId,
        initial: list,
      ),
    );
  }
}

class _VariantsForm extends ConsumerStatefulWidget {
  const _VariantsForm({super.key, required this.itemId, required this.initial});

  final String itemId;
  final List<VariantDraft> initial;

  @override
  ConsumerState<_VariantsForm> createState() => _VariantsFormState();
}

class _VariantsFormState extends ConsumerState<_VariantsForm> {
  final _formKey = GlobalKey<FormState>();
  late final List<_Row> _rows = [for (final v in widget.initial) _Row(v)];
  final _removedIds = <String>[];
  bool _saving = false;
  bool _dirty = false;
  String? _error;

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  void _touch() => setState(() => _dirty = true);

  void _add() {
    _rows.add(_Row(const VariantDraft(label: '')));
    _touch();
  }

  void _remove(int i) {
    final r = _rows.removeAt(i);
    if (r.id != null) _removedIds.add(r.id!);
    r.dispose();
    _touch();
  }

  void _move(int i, int delta) {
    final j = i + delta;
    if (j < 0 || j >= _rows.length) return;
    _rows.insert(j, _rows.removeAt(i));
    _touch();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(adminInventoryRepositoryProvider).saveVariants(
        widget.itemId,
        [for (final r in _rows) r.toDraft()],
        removedIds: _removedIds,
      );
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)
          ?..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(content: Text('Variants saved.')));
        setState(() => _dirty = false);
      }
      // Reloads the list; this editor is rebuilt from the saved data.
      ref.invalidate(adminVariantsProvider(widget.itemId));
      ref.invalidate(adminItemsProvider);
    } on ItemSaveException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Variants', style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          const Text(
            'Sizes or pack options with their own price and stock, e.g. 2 in, 3.5 in, Pair.',
          ),
          const SizedBox(height: 12),
          if (_rows.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('No variants. This item is sold as a single option.'),
            ),
          for (var i = 0; i < _rows.length; i++)
            Card(
              key: ObjectKey(_rows[i]),
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: _rowFields(context, i),
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              key: const Key('add-variant'),
              onPressed: _add,
              icon: const Icon(Icons.add),
              label: const Text('Add variant'),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              key: const Key('save-variants'),
              onPressed: _saving || !_dirty ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save variants'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _rowFields(BuildContext context, int i) {
    final r = _rows[i];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldsWithActions(
          fields: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: TextFormField(
                  contextMenuBuilder: touchTextMenu,
                  key: Key('variant-label-$i'),
                  controller: r.label,
                  decoration: const InputDecoration(labelText: 'Label'),
                  onChanged: (_) => _touch(),
                  validator: validateVariantLabel,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  contextMenuBuilder: touchTextMenu,
                  controller: r.size,
                  decoration: const InputDecoration(labelText: 'Size class'),
                  onChanged: (_) => _touch(),
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Move up',
              icon: const Icon(Icons.arrow_upward),
              onPressed: i == 0 ? null : () => _move(i, -1),
            ),
            IconButton(
              tooltip: 'Move down',
              icon: const Icon(Icons.arrow_downward),
              onPressed: i == _rows.length - 1 ? null : () => _move(i, 1),
            ),
            IconButton(
              tooltip: 'Remove variant',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _remove(i),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextFormField(
                contextMenuBuilder: touchTextMenu,
                controller: r.price,
                inputFormatters: priceInput,
                enabled: !r.priceOnRequest,
                decoration: const InputDecoration(labelText: 'Price (₹)'),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => _touch(),
                validator: (v) =>
                    validateVariantPrice(v, priceOnRequest: r.priceOnRequest),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                contextMenuBuilder: touchTextMenu,
                controller: r.stock,
                readOnly: !r.isNew,
                decoration: InputDecoration(
                  labelText: r.isNew ? 'Starting stock' : 'Stock',
                  helperText: r.isNew ? null : 'Change with Restock',
                ),
                keyboardType: TextInputType.number,
                onChanged: (_) => _touch(),
                validator: r.isNew ? validateCount : null,
              ),
            ),
          ],
        ),
        Wrap(
          spacing: 16,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Switch(
                  key: Key('variant-por-$i'),
                  value: r.priceOnRequest,
                  onChanged: (v) {
                    r.priceOnRequest = v;
                    _touch();
                  },
                ),
                const Text('Price on request'),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Switch(
                  key: Key('variant-published-$i'),
                  value: r.published,
                  onChanged: (v) {
                    r.published = v;
                    _touch();
                  },
                ),
                const Text('Published'),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
