import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/state_views.dart';
import 'admin_inventory_repository.dart';
import '../../../shared/paste_cleanup.dart';
import 'images_editor.dart';
import 'item_draft.dart';
import 'restock_settings_editor.dart';
import 'variants_editor.dart';
import '../../../core/touch_text_menu.dart';

/// Create (`/admin/inventory/new`) or edit (`/admin/inventory/:id`) an item.
class ItemFormPage extends ConsumerWidget {
  const ItemFormPage({super.key, this.itemId});

  /// Null when creating a new item.
  final String? itemId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(adminCategoriesProvider);
    final id = itemId;
    final item = id == null
        ? const AsyncData<ItemDraft?>(null)
        : ref.watch(adminItemProvider(id));

    if (categories.isLoading || item.isLoading) return const LoadingView();
    if (categories.hasError || item.hasError) {
      return ErrorView(
        message: 'Could not load the item.',
        onRetry: () {
          ref.invalidate(adminCategoriesProvider);
          if (id != null) ref.invalidate(adminItemProvider(id));
        },
      );
    }
    if (id != null && item.value == null) {
      return EmptyView(
        message: 'This item no longer exists.',
        action: FilledButton(
          onPressed: () => context.go('/admin/inventory'),
          child: const Text('Back to inventory'),
        ),
      );
    }
    return ItemForm(
      key: ValueKey(id ?? 'new'),
      itemId: id,
      initial: item.value,
      categories: categories.value ?? const [],
    );
  }
}

class ItemForm extends ConsumerStatefulWidget {
  const ItemForm({
    super.key,
    required this.itemId,
    required this.initial,
    required this.categories,
  });

  final String? itemId;
  final ItemDraft? initial;
  final List<CategoryOption> categories;

  @override
  ConsumerState<ItemForm> createState() => _ItemFormState();
}

class _ItemFormState extends ConsumerState<ItemForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _slug;
  late final TextEditingController _description;
  late final TextEditingController _price;
  late final TextEditingController _sku;
  late final TextEditingController _barcode;
  late final TextEditingController _packSpec;
  late final TextEditingController _stock;
  late final TextEditingController _lowStock;
  final _customBadge = TextEditingController();

  late String _kind;
  String? _categoryId;
  late bool _priceOnRequest;
  late bool _published;
  late List<String> _badges;
  bool _slugEdited = false;
  bool _saving = false;
  String? _error;

  bool get _isNew => widget.itemId == null;

  @override
  void initState() {
    super.initState();
    final d = widget.initial;
    _name = TextEditingController(text: d?.name ?? '');
    _slug = TextEditingController(text: d?.slug ?? '');
    _description = TextEditingController(text: d?.description ?? '');
    _price = TextEditingController(
      text: d?.basePrice == null ? '' : _fmt(d!.basePrice!),
    );
    _sku = TextEditingController(text: d?.sku ?? '');
    _barcode = TextEditingController(text: d?.barcode ?? '');
    _packSpec = TextEditingController(text: d?.packSpec ?? '');
    _stock = TextEditingController(text: '${d?.stockQuantity ?? 0}');
    _lowStock = TextEditingController(text: '${d?.lowStockThreshold ?? 3}');
    _kind = d?.kind ?? 'livestock';
    final cat = d?.categoryId;
    _categoryId = widget.categories.any((c) => c.id == cat) ? cat : null;
    _priceOnRequest = d?.priceOnRequest ?? false;
    _published = d?.isPublished ?? false;
    _badges = List.of(d?.badges ?? const []);
    _slugEdited = !_isNew; // an existing item's URL never changes by itself
    _name.addListener(() {
      if (!_slugEdited) _slug.text = slugify(_name.text);
    });
  }

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  @override
  void dispose() {
    for (final c in [
      _name,
      _slug,
      _description,
      _price,
      _sku,
      _barcode,
      _packSpec,
      _stock,
      _lowStock,
      _customBadge,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _addCustomBadge() {
    final t = _customBadge.text.trim();
    if (t.isEmpty) return;
    setState(() {
      if (!_badges.contains(t)) _badges.add(t);
      _customBadge.clear();
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final price = _priceOnRequest || _price.text.trim().isEmpty
        ? null
        : double.parse(_price.text.trim());
    final draft = ItemDraft(
      name: _name.text,
      slug: _slug.text,
      kind: _kind,
      categoryId: _categoryId,
      description: _description.text,
      basePrice: price,
      priceOnRequest: _priceOnRequest,
      sku: _sku.text,
      barcode: _barcode.text,
      packSpec: _packSpec.text,
      stockQuantity:
          int.tryParse(_stock.text.trim()) ??
          widget.initial?.stockQuantity ??
          0,
      lowStockThreshold: int.parse(_lowStock.text.trim()),
      isPublished: _published,
      badges: _badges,
    );
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(adminInventoryRepositoryProvider)
          .saveItem(draft, id: widget.itemId);
      ref.invalidate(adminItemsProvider);
      if (widget.itemId != null) {
        ref.invalidate(adminItemProvider(widget.itemId!));
      }
      if (mounted) context.go('/admin/inventory');
    } on ItemSaveException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final categories = widget.categories.where((c) => c.kind == _kind).toList();
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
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
                        _isNew ? 'New item' : 'Edit item',
                        style: theme.textTheme.headlineSmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextFormField(
                  contextMenuBuilder: touchTextMenu,
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Name'),
                  validator: validateItemName,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  contextMenuBuilder: touchTextMenu,
                  controller: _slug,
                  decoration: const InputDecoration(
                    labelText: 'URL name',
                    helperText:
                        'Used in the item\'s web address, e.g. red-oranda',
                  ),
                  onChanged: (_) => _slugEdited = true,
                  validator: validateSlug,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _kind,
                  decoration: const InputDecoration(labelText: 'Type'),
                  items: const [
                    DropdownMenuItem(
                      value: 'livestock',
                      child: Text('Livestock'),
                    ),
                    DropdownMenuItem(
                      value: 'dry_goods',
                      child: Text('Dry goods'),
                    ),
                  ],
                  onChanged: (v) => setState(() {
                    _kind = v ?? _kind;
                    if (!widget.categories.any(
                      (c) => c.id == _categoryId && c.kind == _kind,
                    )) {
                      _categoryId = null;
                    }
                  }),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  isExpanded: true,
                  key: ValueKey('cat-$_kind'),
                  initialValue: _categoryId,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('No category'),
                    ),
                    for (final c in categories)
                      DropdownMenuItem<String?>(
                        value: c.id,
                        child: Text(c.name),
                      ),
                  ],
                  onChanged: (v) => setState(() => _categoryId = v),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  contextMenuBuilder: touchTextMenu,
                  controller: _description,
                  decoration: const InputDecoration(labelText: 'Description'),
                  minLines: 3,
                  maxLines: 8,
                ),
                const SizedBox(height: 16),
                SwitchListTile(
                  key: const Key('por-switch'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Price on request'),
                  subtitle: const Text(
                    'Hides the price; customers are asked to enquire.',
                  ),
                  value: _priceOnRequest,
                  onChanged: (v) => setState(() => _priceOnRequest = v),
                ),
                TextFormField(
                  contextMenuBuilder: touchTextMenu,
                  controller: _price,
                  inputFormatters: priceInput,
                  enabled: !_priceOnRequest,
                  decoration: const InputDecoration(
                    labelText: 'Price (₹)',
                    helperText:
                        'Leave empty only if variants carry the prices.',
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (v) =>
                      validatePrice(v, priceOnRequest: _priceOnRequest),
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        contextMenuBuilder: touchTextMenu,
                        controller: _stock,
                        readOnly: !_isNew,
                        decoration: InputDecoration(
                          labelText: _isNew ? 'Starting stock' : 'Stock',
                          helperText: _isNew ? null : 'Change with Restock',
                        ),
                        keyboardType: TextInputType.number,
                        validator: _isNew ? validateCount : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        contextMenuBuilder: touchTextMenu,
                        controller: _lowStock,
                        decoration: const InputDecoration(
                          labelText: 'Low-stock level',
                          helperText: 'Warn at or below this',
                        ),
                        keyboardType: TextInputType.number,
                        validator: validateCount,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        contextMenuBuilder: touchTextMenu,
                        controller: _sku,
                        decoration: const InputDecoration(labelText: 'SKU'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        contextMenuBuilder: touchTextMenu,
                        controller: _barcode,
                        decoration: const InputDecoration(labelText: 'Barcode'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  contextMenuBuilder: touchTextMenu,
                  controller: _packSpec,
                  decoration: const InputDecoration(
                    labelText: 'Pack / size',
                    helperText: 'e.g. 500 g tub, 2 in',
                  ),
                ),
                const SizedBox(height: 16),
                Text('Badges', style: theme.textTheme.titleSmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final b in {...suggestedBadges, ..._badges})
                      FilterChip(
                        label: Text(b),
                        selected: _badges.contains(b),
                        onSelected: (on) => setState(() {
                          on ? _badges.add(b) : _badges.remove(b);
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        contextMenuBuilder: touchTextMenu,
                        key: const Key('custom-badge'),
                        controller: _customBadge,
                        decoration: const InputDecoration(
                          labelText: 'Add another badge',
                        ),
                        onSubmitted: (_) => _addCustomBadge(),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Add badge',
                      icon: const Icon(Icons.add),
                      onPressed: _addCustomBadge,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  key: const Key('publish-switch'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Published'),
                  subtitle: const Text('Visible to customers on the website.'),
                  value: _published,
                  onChanged: (v) => setState(() => _published = v),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: _saving
                          ? null
                          : () => context.go('/admin/inventory'),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Save'),
                    ),
                  ],
                ),
                const SizedBox(height: 32),
                const Divider(),
                const SizedBox(height: 16),
                if (_isNew)
                  const Text(
                    'Save the item first, then open it again to add photos and variants (sizes or pack options).',
                  )
                else ...[
                  RestockSettingsEditor(itemId: widget.itemId!),
                  const SizedBox(height: 32),
                  const Divider(),
                  const SizedBox(height: 16),
                  ImagesEditor(itemId: widget.itemId!),
                  const SizedBox(height: 32),
                  const Divider(),
                  const SizedBox(height: 16),
                  VariantsEditor(itemId: widget.itemId!),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
