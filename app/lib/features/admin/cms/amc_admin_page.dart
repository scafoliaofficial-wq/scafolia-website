import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/state_views.dart';
import '../../cms/plan_price.dart';
import 'admin_cms_models.dart';
import 'admin_cms_repository.dart';
import '../widgets/admin_list_tile.dart';
import '../widgets/admin_reorder_list.dart';
import '../../../core/touch_text_menu.dart';

/// `/admin/cms/amc`: the maintenance plan tiers shown on the public AMC page.
class AmcAdminPage extends ConsumerStatefulWidget {
  const AmcAdminPage({super.key});

  @override
  ConsumerState<AmcAdminPage> createState() => _AmcAdminPageState();
}

class _AmcAdminPageState extends ConsumerState<AmcAdminPage> {
  bool _busy = false;

  void _toast(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _run(Future<void> Function() action, [String? done]) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (done != null && mounted) _toast(done);
    } on CmsAdminException catch (e) {
      if (mounted) _toast(e.message);
    } finally {
      ref.invalidate(adminTiersProvider);
      refreshPublicTiers(ref);
      if (mounted) await waitForReload(ref, adminTiersProvider);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit(List<AdminTier> all, {AdminTier? existing}) async {
    final draft = await showDialog<TierDraft>(
      context: context,
      builder: (_) => _TierDialog(existing: existing),
    );
    if (draft == null) return;
    final repo = ref.read(adminCmsRepositoryProvider);
    await _run(
      () => existing == null
          ? repo.addTier(
              draft,
              sortOrder: all.isEmpty
                  ? 0
                  : all
                            .map((t) => t.sortOrder)
                            .reduce((a, b) => a > b ? a : b) +
                        1,
            )
          : repo.updateTier(existing.id, draft),
      'Tier saved.',
    );
  }

  Future<void> _delete(AdminTier t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Delete "${t.name}"?'),
        content: const Text(
          'It will disappear from the public AMC page. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('delete-confirm'),
            onPressed: () => Navigator.of(c).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(
      () => ref.read(adminCmsRepositoryProvider).deleteTier(t.id),
      'Tier deleted.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final tiers = ref.watch(adminTiersProvider);
    final repo = ref.read(adminCmsRepositoryProvider);
    return Material(
      type: MaterialType.transparency,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Back to content',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => context.go('/admin/cms'),
                ),
                Expanded(
                  child: Text(
                    'AMC plans',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
                tiers.maybeWhen(
                  data: (all) => FilledButton.icon(
                    key: const Key('add-tier'),
                    icon: const Icon(Icons.add),
                    label: const Text('Add tier'),
                    onPressed: _busy ? null : () => _edit(all),
                  ),
                  orElse: () => const SizedBox.shrink(),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: tiers.when(
                loading: () => const LoadingView(),
                error: (_, _) => ErrorView(
                  message: 'Could not load AMC plans.',
                  onRetry: () => ref.invalidate(adminTiersProvider),
                ),
                data: (all) => all.isEmpty
                    ? const EmptyView(
                        message: 'No AMC plans yet. Add your first tier.',
                      )
                    : AdminReorderList(
                        items: all,
                        keyOf: (t) => Key('tier-${t.id}'),
                        onMove: _busy
                            ? null
                            : (from, to) =>
                                  _run(() => repo.moveTier(all, from, to)),
                        itemBuilder: (_, t, handle) {
                          return Card(
                            margin: EdgeInsets.zero,
                            child: AdminListTile(
                              title: Text(t.name),
                              subtitle: Text(
                                [
                                  if ((t.priceText ?? '').isNotEmpty)
                                    onePricePerLine(t.priceText!)
                                        .replaceAll('\n', ', '),
                                  '${t.features.length} feature${t.features.length == 1 ? '' : 's'}',
                                  if (!t.isPublished) 'Hidden',
                                ].join(' · '),
                              ),
                              actions: [
                                handle,
                                IconButton(
                                  tooltip: 'Edit',
                                  icon: const Icon(Icons.edit_outlined),
                                  onPressed: _busy
                                      ? null
                                      : () => _edit(all, existing: t),
                                ),
                                IconButton(
                                  tooltip: 'Delete',
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: _busy ? null : () => _delete(t),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TierDialog extends StatefulWidget {
  const _TierDialog({this.existing});
  final AdminTier? existing;

  @override
  State<_TierDialog> createState() => _TierDialogState();
}

class _TierDialogState extends State<_TierDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TierDraft _initial =
      widget.existing?.toDraft() ?? const TierDraft();
  late final _name = TextEditingController(text: _initial.name);
  late final _price = TextEditingController(
    text: onePricePerLine(_initial.priceText),
  );
  late final List<TextEditingController> _features = [
    for (final f in _initial.features) TextEditingController(text: f),
  ];
  late bool _published = _initial.isPublished;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    for (final c in _features) {
      c.dispose();
    }
    super.dispose();
  }

  void _move(int i, int by) {
    final j = i + by;
    if (j < 0 || j >= _features.length) return;
    setState(() {
      final c = _features.removeAt(i);
      _features.insert(j, c);
    });
  }

  void _submit() {
    final draft = TierDraft(
      name: _name.text,
      priceText: _price.text,
      features: [for (final c in _features) c.text],
      isPublished: _published,
    );
    final formOk = _formKey.currentState?.validate() ?? false;
    final problem = draft.validate();
    if (!formOk) return;
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    Navigator.of(context).pop(draft);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'Add tier' : 'Edit tier'),
      content: SizedBox(
        width: 480,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  contextMenuBuilder: touchTextMenu,
                  key: const Key('tier-name'),
                  controller: _name,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Name (e.g. Gold)',
                  ),
                  validator: validateTierName,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  contextMenuBuilder: touchTextMenu,
                  key: const Key('tier-price'),
                  controller: _price,
                  // Return starts a new line instead of leaving the field.
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  minLines: 3,
                  maxLines: 8,
                  decoration: const InputDecoration(
                    labelText: 'Price text (optional)',
                    alignLabelWithHint: true,
                    hintText: '1–2 ft: ₹1,500\n3–4 ft: ₹2,500',
                    helperText:
                        'One size and price per line, or text such as '
                        '“From ₹1,500/month”.',
                    helperMaxLines: 3,
                  ),
                  validator: (v) => validateMaxLength(v, maxTierPriceText),
                ),
                const SizedBox(height: 16),
                Text('Features', style: Theme.of(context).textTheme.titleSmall),
                for (var i = 0; i < _features.length; i++)
                  FieldsWithActions(
                    key: ObjectKey(_features[i]),
                    fields: TextFormField(
                      contextMenuBuilder: touchTextMenu,
                      key: Key('feature-$i'),
                      controller: _features[i],
                      decoration: InputDecoration(
                        labelText: 'Feature ${i + 1}',
                      ),
                      validator: (v) => (v ?? '').trim().length > 120
                          ? 'At most 120 characters'
                          : null,
                    ),
                    actions: [
                      IconButton(
                        tooltip: 'Move feature ${i + 1} up',
                        icon: const Icon(Icons.arrow_upward),
                        onPressed: i == 0 ? null : () => _move(i, -1),
                      ),
                      IconButton(
                        tooltip: 'Move feature ${i + 1} down',
                        icon: const Icon(Icons.arrow_downward),
                        onPressed: i == _features.length - 1
                            ? null
                            : () => _move(i, 1),
                      ),
                      IconButton(
                        tooltip: 'Remove feature ${i + 1}',
                        icon: const Icon(Icons.close),
                        onPressed: () =>
                            setState(() => _features.removeAt(i).dispose()),
                      ),
                    ],
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    key: const Key('add-feature'),
                    icon: const Icon(Icons.add),
                    label: const Text('Add feature'),
                    onPressed: _features.length >= maxTierFeatures
                        ? null
                        : () => setState(
                            () => _features.add(TextEditingController()),
                          ),
                  ),
                ),
                if (_error != null)
                  Text(
                    _error!,
                    key: const Key('tier-error'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                SwitchListTile(
                  key: const Key('tier-published'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show on the public site'),
                  value: _published,
                  onChanged: (v) => setState(() => _published = v),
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
          key: const Key('tier-save'),
          onPressed: _submit,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
