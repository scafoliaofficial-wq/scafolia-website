import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/admin_data_table.dart';
import '../../../core/responsive.dart';
import 'admin_category.dart';
import 'admin_inventory_repository.dart';
import 'item_draft.dart';
import '../../../core/touch_text_menu.dart';

/// `/admin/inventory/categories`: add, rename, reorder and delete categories.
class CategoriesPage extends ConsumerStatefulWidget {
  const CategoriesPage({super.key});

  @override
  ConsumerState<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends ConsumerState<CategoriesPage> {
  String? _error;

  AdminInventoryRepository get _repo =>
      ref.read(adminInventoryRepositoryProvider);

  void _refresh() {
    ref.invalidate(adminCategoryListProvider);
    ref.invalidate(adminCategoriesProvider); // the item form's dropdown
    ref.invalidate(adminItemsProvider); // category names in the item list
  }

  Future<void> _edit({AdminCategory? existing}) async {
    final draft = await showDialog<CategoryDraft>(
      context: context,
      builder: (_) => CategoryDialog(existing: existing),
    );
    if (draft == null) return;
    try {
      await _repo.saveCategory(draft, id: existing?.id);
      if (mounted) setState(() => _error = null);
      _refresh();
    } on ItemSaveException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _delete(AdminCategory c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete "${c.name}"?'),
        content: Text(
          c.itemCount == 0
              ? 'No items use this category.'
              : '${c.itemCount} item${c.itemCount == 1 ? '' : 's'} will be kept but '
                    'will have no category.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _repo.deleteCategory(c.id);
      if (mounted) setState(() => _error = null);
      _refresh();
    } on ItemSaveException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cats = ref.watch(adminCategoryListProvider);
    final theme = Theme.of(context);
    final columns = <AdminColumn<AdminCategory>>[
      AdminColumn(
        label: 'Name',
        sortValue: (c) => c.name.toLowerCase(),
        cell: (c) => Text(c.name),
      ),
      AdminColumn(
        label: 'URL name',
        sortValue: (c) => c.slug,
        cell: (c) => Text(c.slug),
      ),
      AdminColumn(
        label: 'Type',
        sortValue: (c) => c.kind,
        cell: (c) => Text(c.kindLabel),
      ),
      AdminColumn(
        label: 'Order',
        numeric: true,
        sortValue: (c) => c.sortOrder,
        cell: (c) => Text('${c.sortOrder}'),
      ),
      AdminColumn(
        label: 'Items',
        numeric: true,
        sortValue: (c) => c.itemCount,
        cell: (c) => Text('${c.itemCount}'),
      ),
      AdminColumn(
        label: '',
        cell: (c) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              key: Key('edit-${c.id}'),
              tooltip: 'Edit',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _edit(existing: c),
            ),
            IconButton(
              key: Key('delete-${c.id}'),
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _delete(c),
            ),
          ],
        ),
      ),
    ];

    return Padding(
      padding: const EdgeInsets.all(16),
      child: AdminDataTable<AdminCategory>(
        minTableWidth: 960,
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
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
                    'Categories',
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
                FilledButton.icon(
                  key: const Key('add-category'),
                  onPressed: () => _edit(),
                  icon: const Icon(Icons.add),
                  label: Text(context.isMobile ? 'Add' : 'Add category'),
                ),
              ],
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            const SizedBox(height: 8),
          ],
        ),
        columns: columns,
        rows: cats.value,
        isLoading: cats.isLoading && !cats.hasValue,
        error: cats.hasError && !cats.hasValue ? cats.error : null,
        onRetry: () => ref.invalidate(adminCategoryListProvider),
        emptyMessage: 'No categories yet.',
        onRowTap: (c) => _edit(existing: c),
      ),
    );
  }
}

/// Add / edit dialog. Pops a [CategoryDraft], or null if cancelled.
class CategoryDialog extends StatefulWidget {
  const CategoryDialog({super.key, this.existing});

  final AdminCategory? existing;

  @override
  State<CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<CategoryDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _slug;
  late final TextEditingController _order;
  late String _kind;
  late bool _slugEdited;

  bool get _isNew => widget.existing == null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _name = TextEditingController(text: e?.name ?? '');
    _slug = TextEditingController(text: e?.slug ?? '');
    _order = TextEditingController(text: '${e?.sortOrder ?? 0}');
    _kind = e?.kind ?? 'livestock';
    _slugEdited = !_isNew;
    _name.addListener(() {
      if (!_slugEdited) _slug.text = slugify(_name.text);
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _slug.dispose();
    _order.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      CategoryDraft(
        name: _name.text,
        slug: _slug.text,
        kind: _kind,
        sortOrder: int.parse(_order.text.trim()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // The type of a category in use is locked so its items never end up under
    // a category of the other type.
    final typeLocked = (widget.existing?.itemCount ?? 0) > 0;
    return AlertDialog(
      title: Text(_isNew ? 'Add category' : 'Edit category'),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  contextMenuBuilder: touchTextMenu,
                  controller: _name,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Name'),
                  validator: validateItemName,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  contextMenuBuilder: touchTextMenu,
                  controller: _slug,
                  decoration: const InputDecoration(labelText: 'URL name'),
                  onChanged: (_) => _slugEdited = true,
                  validator: validateSlug,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _kind,
                  decoration: InputDecoration(
                    labelText: 'Type',
                    helperText: typeLocked
                        ? 'Locked while items use this category'
                        : null,
                  ),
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
                  onChanged: typeLocked
                      ? null
                      : (v) => setState(() => _kind = v ?? _kind),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  contextMenuBuilder: touchTextMenu,
                  controller: _order,
                  decoration: const InputDecoration(
                    labelText: 'Order',
                    helperText: 'Smaller numbers show first',
                  ),
                  keyboardType: TextInputType.number,
                  validator: validateCount,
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
        FilledButton(onPressed: _submit, child: const Text('Save')),
      ],
    );
  }
}
