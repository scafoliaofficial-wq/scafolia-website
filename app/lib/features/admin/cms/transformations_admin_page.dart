import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/media/file_picker.dart';
import '../../../core/media/media_repository.dart';
import '../../../core/media/media_url.dart';
import '../../../shared/admin_image_picker.dart';
import '../../../shared/app_network_image.dart';
import '../../../shared/state_views.dart';
import 'admin_cms_models.dart';
import 'admin_cms_repository.dart';

/// `/admin/cms/transformations`: before/after pairs for the public slider.
class TransformationsAdminPage extends ConsumerStatefulWidget {
  const TransformationsAdminPage({super.key, this.picker});

  /// Replaceable in tests; defaults to the browser file dialog.
  final ImagePickerFn? picker;

  @override
  ConsumerState<TransformationsAdminPage> createState() =>
      _TransformationsAdminPageState();
}

class _TransformationsAdminPageState
    extends ConsumerState<TransformationsAdminPage> {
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
      ref.invalidate(adminTransformationsProvider);
      refreshPublicTransformations(ref);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit(
    List<AdminTransformation> all, {
    AdminTransformation? existing,
  }) async {
    final draft = await showDialog<TransformationDraft>(
      context: context,
      builder: (_) => _PairDialog(existing: existing, picker: widget.picker),
    );
    if (draft == null) return;
    final repo = ref.read(adminCmsRepositoryProvider);
    await _run(
      () => existing == null
          ? repo.addTransformation(
              draft,
              sortOrder: all.isEmpty
                  ? 0
                  : all
                            .map((t) => t.sortOrder)
                            .reduce((a, b) => a > b ? a : b) +
                        1,
            )
          : repo.updateTransformation(existing.id, draft),
      'Transformation saved.',
    );
  }

  Future<void> _delete(AdminTransformation t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this transformation?'),
        content: const Text(
          'It will disappear from the public site. This cannot be undone.',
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
      () => ref.read(adminCmsRepositoryProvider).deleteTransformation(t.id),
      'Transformation deleted.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(adminTransformationsProvider);
    final repo = ref.read(adminCmsRepositoryProvider);
    final mediaUrl = ref.watch(mediaUrlProvider);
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
                    'Before & after',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
                list.maybeWhen(
                  data: (all) => FilledButton.icon(
                    key: const Key('add-transformation'),
                    icon: const Icon(Icons.add),
                    label: const Text('Add pair'),
                    onPressed: _busy ? null : () => _edit(all),
                  ),
                  orElse: () => const SizedBox.shrink(),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: list.when(
                loading: () => const LoadingView(),
                error: (_, _) => ErrorView(
                  message: 'Could not load transformations.',
                  onRetry: () => ref.invalidate(adminTransformationsProvider),
                ),
                data: (all) => all.isEmpty
                    ? const EmptyView(
                        message:
                            'No before/after pairs yet. Add your first one.',
                      )
                    : ListView.separated(
                        itemCount: all.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final t = all[i];
                          return Card(
                            key: Key('transformation-${t.id}'),
                            child: ListTile(
                              leading: SizedBox(
                                width: 132,
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: AppNetworkImage(
                                        url: mediaUrl(t.beforePath),
                                        aspectRatio: 1,
                                        semanticLabel: 'Before',
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: AppNetworkImage(
                                        url: mediaUrl(t.afterPath),
                                        aspectRatio: 1,
                                        semanticLabel: 'After',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              title: Text(
                                (t.caption ?? '').isEmpty
                                    ? 'No caption'
                                    : t.caption!,
                              ),
                              subtitle: t.isPublished
                                  ? null
                                  : const Text('Hidden'),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Move up',
                                    icon: const Icon(Icons.arrow_upward),
                                    onPressed: _busy || i == 0
                                        ? null
                                        : () => _run(
                                            () => repo.moveTransformation(
                                              all,
                                              i,
                                              -1,
                                            ),
                                          ),
                                  ),
                                  IconButton(
                                    tooltip: 'Move down',
                                    icon: const Icon(Icons.arrow_downward),
                                    onPressed: _busy || i == all.length - 1
                                        ? null
                                        : () => _run(
                                            () => repo.moveTransformation(
                                              all,
                                              i,
                                              1,
                                            ),
                                          ),
                                  ),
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

class _PairDialog extends ConsumerStatefulWidget {
  const _PairDialog({this.existing, this.picker});
  final AdminTransformation? existing;
  final ImagePickerFn? picker;

  @override
  ConsumerState<_PairDialog> createState() => _PairDialogState();
}

class _PairDialogState extends ConsumerState<_PairDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TransformationDraft _initial =
      widget.existing?.toDraft() ?? const TransformationDraft();
  late final _caption = TextEditingController(text: _initial.caption);
  late String? _before = _initial.beforePath;
  late String? _after = _initial.afterPath;
  late bool _published = _initial.isPublished;
  String? _error;

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  TransformationDraft get _draft => TransformationDraft(
    caption: _caption.text,
    beforePath: _before,
    afterPath: _after,
    isPublished: _published,
  );

  void _submit() {
    final formOk = _formKey.currentState?.validate() ?? false;
    final problem = _draft.validate();
    if (problem != null && (_before == null || _after == null)) {
      setState(() => _error = problem);
      return;
    }
    if (!formOk) return;
    Navigator.of(context).pop(_draft);
  }

  Widget _slot(
    String label,
    String keyName,
    String? path,
    ValueChanged<String?> set,
  ) {
    final mediaUrl = ref.watch(mediaUrlProvider);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 4),
          if (path != null)
            AppNetworkImage(
              key: Key('$keyName-image'),
              url: mediaUrl(path),
              aspectRatio: 1,
              semanticLabel: '$label photo',
            ),
          AdminImagePicker(
            bucket: MediaBucket.publicMedia,
            folder: 'transformations',
            label: path == null ? 'Upload' : 'Replace',
            picker: widget.picker,
            onUploaded: (up) => setState(() {
              set(up.path);
              _error = null;
            }),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.existing == null ? 'Add before & after' : 'Edit before & after',
      ),
      content: SizedBox(
        width: 520,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _slot('Before', 'before', _before, (p) => _before = p),
                    const SizedBox(width: 12),
                    _slot('After', 'after', _after, (p) => _after = p),
                  ],
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _error!,
                      key: const Key('pair-error'),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('pair-caption'),
                  controller: _caption,
                  decoration: const InputDecoration(
                    labelText: 'Caption (optional)',
                  ),
                  validator: (v) => validateMaxLength(v, 200),
                ),
                SwitchListTile(
                  key: const Key('pair-published'),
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
          key: const Key('pair-save'),
          onPressed: _submit,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
