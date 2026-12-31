import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'admin_inventory_repository.dart';
import 'admin_item.dart';
import 'item_draft.dart';
import 'variant_draft.dart';
import '../../../core/touch_text_menu.dart';

/// Opens the restock dialog for [item]. Returns true if stock was added.
Future<bool> showRestockDialog(BuildContext context, AdminItem item) async {
  final done = await showDialog<bool>(
    context: context,
    builder: (_) => RestockDialog(item: item),
  );
  return done ?? false;
}

/// "Stock arrived" dialog: pick the item or one of its variants, enter how
/// many units came in. The database records the movement in the stock history.
class RestockDialog extends ConsumerStatefulWidget {
  const RestockDialog({super.key, required this.item});

  final AdminItem item;

  @override
  ConsumerState<RestockDialog> createState() => _RestockDialogState();
}

class _RestockDialogState extends ConsumerState<RestockDialog> {
  final _formKey = GlobalKey<FormState>();
  final _qty = TextEditingController();
  String? _variantId; // null = the item itself
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _qty.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(adminInventoryRepositoryProvider)
          .restock(
            widget.item.id,
            variantId: _variantId,
            qty: int.parse(_qty.text.trim()),
          );
      ref.invalidate(adminItemsProvider);
      ref.invalidate(adminItemProvider(widget.item.id));
      ref.invalidate(adminVariantsProvider(widget.item.id));
      ref.invalidate(stockMovementsProvider(widget.item.id));
      if (mounted) Navigator.of(context).pop(true);
    } on ItemSaveException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final AsyncValue<List<VariantDraft>> variants = item.variantCount == 0
        ? const AsyncData<List<VariantDraft>>([])
        : ref.watch(adminVariantsProvider(item.id));
    return AlertDialog(
      title: Text('Restock ${item.name}'),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (variants.isLoading)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else ...[
                  if (item.variantCount > 0 && variants.hasError)
                    Text(
                      'Could not load variants.',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  DropdownButtonFormField<String?>(
                    isExpanded: true,
                    key: const Key('restock-target'),
                    initialValue: _variantId,
                    decoration: const InputDecoration(
                      labelText: 'What arrived',
                    ),
                    items: [
                      DropdownMenuItem<String?>(
                        value: null,
                        child: Text(
                          '${item.name} (${item.stockQuantity} in stock)',
                        ),
                      ),
                      for (final v in (variants.value ?? const []))
                        DropdownMenuItem<String?>(
                          value: v.id,
                          child: Text(
                            '${v.label} (${v.stockQuantity} in stock)',
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() => _variantId = v),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    contextMenuBuilder: touchTextMenu,
                    key: const Key('restock-qty'),
                    controller: _qty,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Units received',
                    ),
                    keyboardType: TextInputType.number,
                    onFieldSubmitted: (_) => _submit(),
                    validator: validateRestockQty,
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving || variants.isLoading ? null : _submit,
          child: _saving
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Add stock'),
        ),
      ],
    );
  }
}
