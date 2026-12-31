import 'package:material_ui/material_ui.dart';

import '../../../core/format.dart';
import '../orders/order_models.dart' show OrderableItem, OrderableVariant;
import 'quotation_models.dart';
import '../../../core/touch_text_menu.dart';

String _plain(double? v) => v == null ? '' : formatQty(v);

/// Adds or changes one line. With [inventory] the admin first picks a product,
/// which fills in the description and price; without it everything is typed.
class QuotationLineDialog extends StatefulWidget {
  const QuotationLineDialog({super.key, this.inventory, this.line});

  final List<OrderableItem>? inventory;

  /// The line being changed, or null when adding.
  final QuotationLine? line;

  @override
  State<QuotationLineDialog> createState() => _QuotationLineDialogState();
}

class _QuotationLineDialogState extends State<QuotationLineDialog> {
  final _form = GlobalKey<FormState>();
  late final _description = TextEditingController(
    text: widget.line?.description,
  );
  late final _qty = TextEditingController(text: _plain(widget.line?.qty ?? 1));
  late final _price = TextEditingController(
    text: _plain(widget.line?.unitPrice),
  );
  OrderableItem? _item;
  OrderableVariant? _variant;
  String? _pickError;

  @override
  void dispose() {
    _description.dispose();
    _qty.dispose();
    _price.dispose();
    super.dispose();
  }

  /// Fills in what the picked product says; both can still be changed.
  void _pick(OrderableItem item, OrderableVariant? variant) => setState(() {
    _item = item;
    _variant = variant;
    _pickError = null;
    _description.text = variant == null
        ? item.name
        : '${item.name} (${variant.label})';
    _price.text = _plain(item.hasVariants ? variant?.price : item.basePrice);
  });

  void _submit() {
    final ok = _form.currentState!.validate();
    if (widget.inventory != null) {
      final problem = _item == null
          ? 'Choose an item from the list'
          : _item!.hasVariants && _variant == null
          ? 'Choose a size or type below'
          : null;
      if (problem != null) {
        setState(() => _pickError = problem);
        return;
      }
    }
    if (!ok) return;
    Navigator.of(context).pop(
      QuotationLine(
        itemId: widget.inventory == null ? widget.line?.itemId : _item!.id,
        variantId: widget.inventory == null
            ? widget.line?.variantId
            : _variant?.id,
        description: _description.text.trim(),
        qty: parseAmount(_qty.text)!,
        unitPrice: parseAmount(_price.text)!,
      ),
    );
  }

  Widget _picker(List<OrderableItem> items) => Autocomplete<OrderableItem>(
    displayStringForOption: (o) => o.name,
    optionsBuilder: (v) {
      final q = v.text.trim().toLowerCase();
      return items.where((i) => q.isEmpty || i.name.toLowerCase().contains(q));
    },
    onSelected: (o) => _pick(o, null),
    fieldViewBuilder: (context, controller, focus, _) => TextField(
      contextMenuBuilder: touchTextMenu,
      key: const Key('quote-line-item'),
      controller: controller,
      focusNode: focus,
      autofocus: true,
      decoration: InputDecoration(
        labelText: 'Search the inventory',
        prefixIcon: const Icon(Icons.search),
        errorText: _pickError,
      ),
      onChanged: (text) {
        // Typing again undoes an earlier pick.
        if (_item != null && text != _item!.name) {
          setState(() => _item = _variant = null);
        }
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final inventory = widget.inventory;
    return AlertDialog(
      title: Text(
        widget.line != null
            ? 'Change item'
            : inventory != null
            ? 'Add from inventory'
            : 'Add another item',
      ),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (inventory != null) ...[
                  _picker(inventory),
                  const SizedBox(height: 12),
                  if (_item?.hasVariants == true) ...[
                    DropdownButtonFormField<OrderableVariant>(
                      key: ValueKey('variant-${_item!.id}'),
                      isExpanded: true,
                      initialValue: _variant,
                      decoration: const InputDecoration(
                        labelText: 'Size or type',
                      ),
                      items: [
                        for (final v in _item!.variants)
                          DropdownMenuItem(
                            value: v,
                            child: Text(
                              [
                                v.label,
                                if (v.price != null) formatInr(v.price!),
                                '${v.stock} in stock',
                              ].join(' · '),
                            ),
                          ),
                      ],
                      onChanged: (v) => _pick(_item!, v),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
                TextFormField(
                  contextMenuBuilder: touchTextMenu,
                  key: const Key('quote-line-description'),
                  controller: _description,
                  autofocus: inventory == null,
                  maxLength: 200,
                  decoration: const InputDecoration(
                    labelText: 'Description on the quotation',
                    counterText: '',
                  ),
                  validator: (v) => (v ?? '').trim().isEmpty
                      ? 'Enter a description'
                      : validatePrintable(v),
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        contextMenuBuilder: touchTextMenu,
                        key: const Key('quote-line-qty'),
                        controller: _qty,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Quantity',
                        ),
                        validator: (v) {
                          final n = parseAmount(v);
                          if (n == null) return 'Enter a number';
                          if (n == 0) return 'More than 0';
                          return n > 99999 ? 'Too large' : null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        contextMenuBuilder: touchTextMenu,
                        key: const Key('quote-line-price'),
                        controller: _price,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Unit cost (₹)',
                        ),
                        validator: (v) =>
                            parseAmount(v) == null ? 'Enter a price' : null,
                      ),
                    ),
                  ],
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
          key: const Key('quote-line-confirm'),
          onPressed: _submit,
          child: Text(widget.line == null ? 'Add' : 'Done'),
        ),
      ],
    );
  }
}
