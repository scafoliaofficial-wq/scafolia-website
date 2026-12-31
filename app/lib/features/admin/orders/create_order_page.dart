import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/format.dart';
import '../../../shared/customer_validation.dart';
import '../../../shared/paste_cleanup.dart';
import '../dashboard/dashboard_repository.dart';
import 'order_models.dart';
import 'orders_repository.dart';
import '../../../core/touch_text_menu.dart';

/// `/admin/orders/new`: customer details plus line items with an agreed
/// unit price. Saves a draft order; stock only changes when it is confirmed.
class CreateOrderPage extends ConsumerStatefulWidget {
  const CreateOrderPage({super.key, this.initial = const OrderDraft()});

  /// Starting values, e.g. from a lead.
  final OrderDraft initial;

  @override
  ConsumerState<CreateOrderPage> createState() => _CreateOrderPageState();
}

class _CreateOrderPageState extends ConsumerState<CreateOrderPage> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initial.customerName);
  late final _phone = TextEditingController(text: widget.initial.phone);
  late final _notes = TextEditingController(text: widget.initial.notes);
  late List<OrderLine> _lines = [...widget.initial.lines];
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _notes.dispose();
    super.dispose();
  }

  OrderDraft get _draft => OrderDraft(
    customerName: _name.text,
    phone: _phone.text,
    notes: _notes.text,
    inquiryId: widget.initial.inquiryId,
    lines: _lines,
  );

  void _addLine(OrderLine line) {
    setState(() {
      final i = _lines.indexWhere(line.sameProduct);
      if (i >= 0) {
        final q = (_lines[i].qty + line.qty).clamp(1, maxOrderQty);
        // Keep the price the admin just typed for the merged line.
        _lines[i] = OrderLine(
          itemId: line.itemId,
          name: line.name,
          variantId: line.variantId,
          variantLabel: line.variantLabel,
          qty: q,
          unitPrice: line.unitPrice,
          stock: line.stock,
        );
      } else {
        _lines = [..._lines, line];
      }
      _error = null;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final formOk = _formKey.currentState?.validate() ?? false;
    final problem = _draft.validate();
    if (!formOk) return;
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    try {
      final id = await ref.read(ordersRepositoryProvider).create(_draft);
      ref.invalidate(adminOrdersProvider);
      ref.invalidate(ordersThisWeekProvider);
      messenger.showSnackBar(
        const SnackBar(content: Text('Order created as a draft.')),
      );
      router.go('/admin/orders/$id');
    } on OrderException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _openAdd(List<OrderableItem> items) async {
    final line = await showDialog<OrderLine>(
      context: context,
      builder: (_) => AddLineDialog(items: items),
    );
    if (line != null) _addLine(line);
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(orderableItemsProvider);
    final theme = Theme.of(context);
    return Material(
      type: MaterialType.transparency,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Form(
              key: _formKey,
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
                      Text('New order', style: theme.textTheme.headlineSmall),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    contextMenuBuilder: touchTextMenu,
                    key: const Key('order-name'),
                    controller: _name,
                    decoration: const InputDecoration(
                      labelText: 'Customer name',
                    ),
                    validator: (v) =>
                        validateCustomerName(v)
                            ?.replaceAll('your name', 'the customer name'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    contextMenuBuilder: touchTextMenu,
                    key: const Key('order-phone'),
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    inputFormatters: phoneInput,
                    decoration: const InputDecoration(labelText: 'Phone'),
                    validator: (v) => validateCustomerPhone(v)
                        ?.replaceAll('your phone number', 'the customer phone'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    contextMenuBuilder: touchTextMenu,
                    key: const Key('order-notes'),
                    controller: _notes,
                    maxLines: 3,
                    maxLength: maxOrderNotes,
                    decoration: const InputDecoration(
                      labelText: 'Notes (optional)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Items',
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      catalog.when(
                        loading: () => const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        error: (_, _) => TextButton(
                          onPressed: () =>
                              ref.invalidate(orderableItemsProvider),
                          child: const Text('Retry loading items'),
                        ),
                        data: (items) => FilledButton.icon(
                          key: const Key('add-line'),
                          icon: const Icon(Icons.add),
                          label: const Text('Add item'),
                          onPressed: _lines.length >= maxOrderLines
                              ? null
                              : () => _openAdd(items),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  if (_lines.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text('No items yet.', key: Key('no-lines')),
                    )
                  else
                    Card(
                      child: Column(
                        children: [
                          for (var i = 0; i < _lines.length; i++)
                            _LineTile(
                              key: Key('line-$i'),
                              line: _lines[i],
                              onRemove: () => setState(
                                () => _lines = [..._lines]..removeAt(i),
                              ),
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      'Total: ${formatInr(_draft.total)}',
                      key: const Key('order-total'),
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        _error!,
                        key: const Key('order-error'),
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                  const SizedBox(height: 16),
                  FilledButton(
                    key: const Key('order-save'),
                    onPressed: _saving ? null : _save,
                    child: Text(_saving ? 'Saving…' : 'Create order'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LineTile extends StatelessWidget {
  const _LineTile({super.key, required this.line, required this.onRemove});
  final OrderLine line;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final warn = line.exceedsStock;
    return ListTile(
      title: Text(line.title),
      subtitle: Text(
        '${line.qty} × ${formatInr(line.unitPrice)} = ${formatInr(line.lineTotal)}'
        '${warn ? '\nOnly ${line.stock} in stock. Confirming will fail until restocked.' : ''}',
        style: warn
            ? TextStyle(color: Theme.of(context).colorScheme.error)
            : null,
      ),
      isThreeLine: warn,
      trailing: IconButton(
        tooltip: 'Remove ${line.title}',
        icon: const Icon(Icons.delete_outline),
        onPressed: onRemove,
      ),
    );
  }
}

/// Pick an item (and variant), a quantity and the agreed unit price.
class AddLineDialog extends StatefulWidget {
  const AddLineDialog({super.key, required this.items});
  final List<OrderableItem> items;

  @override
  State<AddLineDialog> createState() => _AddLineDialogState();
}

class _AddLineDialogState extends State<AddLineDialog> {
  final _formKey = GlobalKey<FormState>();
  final _qty = TextEditingController(text: '1');
  final _price = TextEditingController();
  OrderableItem? _item;
  OrderableVariant? _variant;
  String? _pickError;

  @override
  void dispose() {
    _qty.dispose();
    _price.dispose();
    super.dispose();
  }

  void _prefillPrice() {
    final p =
        _variant?.price ??
        (_item?.hasVariants == true ? null : _item?.basePrice);
    _price.text = p == null
        ? ''
        : (p == p.roundToDouble()
              ? p.toStringAsFixed(0)
              : p.toStringAsFixed(2));
  }

  void _submit() {
    final formOk = _formKey.currentState?.validate() ?? false;
    final item = _item;
    if (item == null) {
      setState(() => _pickError = 'Choose an item');
      return;
    }
    if (item.hasVariants && _variant == null) {
      setState(() => _pickError = 'Choose a variant');
      return;
    }
    if (!formOk) return;
    Navigator.of(context).pop(
      OrderLine(
        itemId: item.id,
        name: item.name,
        variantId: _variant?.id,
        variantLabel: _variant?.label,
        qty: int.parse(_qty.text.trim()),
        unitPrice: double.parse(_price.text.trim()),
        stock: _variant?.stock ?? item.stock,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add item'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Autocomplete<OrderableItem>(
                  displayStringForOption: (o) => o.name,
                  optionsBuilder: (v) {
                    final q = v.text.trim().toLowerCase();
                    return widget.items.where(
                      (i) => q.isEmpty || i.name.toLowerCase().contains(q),
                    );
                  },
                  onSelected: (o) => setState(() {
                    _item = o;
                    _variant = null;
                    _pickError = null;
                    _prefillPrice();
                  }),
                  fieldViewBuilder: (context, ctl, focus, onSubmit) =>
                      TextField(
                        contextMenuBuilder: touchTextMenu,
                        key: const Key('line-item'),
                        controller: ctl,
                        focusNode: focus,
                        autofocus: true,
                        decoration: InputDecoration(
                          labelText: 'Item',
                          errorText: _pickError,
                        ),
                        onChanged: (_) {
                          // Typing again invalidates an earlier pick.
                          if (_item != null && ctl.text != _item!.name) {
                            setState(() {
                              _item = null;
                              _variant = null;
                            });
                          }
                        },
                      ),
                ),
                if (_item?.hasVariants == true) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<OrderableVariant>(
                    isExpanded: true,
                    key: const Key('line-variant'),
                    initialValue: _variant,
                    decoration: const InputDecoration(labelText: 'Variant'),
                    items: [
                      for (final v in _item!.variants)
                        DropdownMenuItem(
                          value: v,
                          child: Text('${v.label} (${v.stock} in stock)'),
                        ),
                    ],
                    onChanged: (v) => setState(() {
                      _variant = v;
                      _pickError = null;
                      _prefillPrice();
                    }),
                  ),
                ],
                const SizedBox(height: 12),
                TextFormField(
                  contextMenuBuilder: touchTextMenu,
                  key: const Key('line-qty'),
                  controller: _qty,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Quantity'),
                  validator: validateQty,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  contextMenuBuilder: touchTextMenu,
                  key: const Key('line-price'),
                  controller: _price,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Unit price (₹)',
                  ),
                  inputFormatters: priceInput,
                  validator: validateUnitPrice,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('line-confirm'),
          onPressed: _submit,
          child: const Text('Add'),
        ),
      ],
    );
  }
}
