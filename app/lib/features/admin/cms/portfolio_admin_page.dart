import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/media/file_picker.dart';
import '../../../core/media/media_repository.dart';
import '../../../core/media/media_url.dart';
import '../../../shared/admin_image_picker.dart';
import '../../../shared/app_network_image.dart';
import '../../../shared/state_views.dart';
import '../../cms/cms_models.dart' show PortfolioStyle;
import 'admin_cms_models.dart';
import 'admin_cms_repository.dart';

/// `/admin/cms/portfolio`: the projects shown on the public Portfolio page.
class PortfolioAdminPage extends ConsumerStatefulWidget {
  const PortfolioAdminPage({super.key, this.picker});

  /// Replaceable in tests; defaults to the browser file dialog.
  final ImagePickerFn? picker;

  @override
  ConsumerState<PortfolioAdminPage> createState() => _PortfolioAdminPageState();
}

class _PortfolioAdminPageState extends ConsumerState<PortfolioAdminPage> {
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
      ref.invalidate(adminProjectsProvider);
      refreshPublicPortfolio(ref);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit(List<AdminProject> all, {AdminProject? existing}) async {
    final draft = await showDialog<ProjectDraft>(
      context: context,
      builder: (_) => _ProjectDialog(existing: existing, picker: widget.picker),
    );
    if (draft == null) return;
    final repo = ref.read(adminCmsRepositoryProvider);
    await _run(
      () => existing == null
          ? repo.addProject(
              draft,
              sortOrder: all.isEmpty
                  ? 0
                  : all
                            .map((p) => p.sortOrder)
                            .reduce((a, b) => a > b ? a : b) +
                        1,
            )
          : repo.updateProject(existing.id, draft),
      'Project saved.',
    );
  }

  Future<void> _delete(AdminProject p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Delete "${p.title}"?'),
        content: const Text(
          'It will disappear from the public Portfolio page. This cannot be undone.',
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
      () => ref.read(adminCmsRepositoryProvider).deleteProject(p.id),
      'Project deleted.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final projects = ref.watch(adminProjectsProvider);
    final repo = ref.read(adminCmsRepositoryProvider);
    final mediaUrl = ref.watch(mediaUrlProvider);
    final theme = Theme.of(context);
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
                    'Portfolio',
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
                projects.maybeWhen(
                  data: (all) => FilledButton.icon(
                    key: const Key('add-project'),
                    icon: const Icon(Icons.add),
                    label: const Text('Add project'),
                    onPressed: _busy ? null : () => _edit(all),
                  ),
                  orElse: () => const SizedBox.shrink(),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: projects.when(
                loading: () => const LoadingView(),
                error: (_, _) => ErrorView(
                  message: 'Could not load projects.',
                  onRetry: () => ref.invalidate(adminProjectsProvider),
                ),
                data: (all) => all.isEmpty
                    ? const EmptyView(
                        message: 'No projects yet. Add your first one.',
                      )
                    : ListView.separated(
                        itemCount: all.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final p = all[i];
                          return Card(
                            key: Key('project-${p.id}'),
                            child: ListTile(
                              leading: SizedBox(
                                width: 64,
                                child: p.imagePath == null
                                    ? const Icon(
                                        Icons.image_not_supported_outlined,
                                      )
                                    : AppNetworkImage(
                                        url: mediaUrl(p.imagePath!),
                                        aspectRatio: 1,
                                        semanticLabel: p.title,
                                      ),
                              ),
                              title: Text(p.title),
                              subtitle: Text(
                                [
                                  p.style.label,
                                  if ((p.tankSize ?? '').isNotEmpty)
                                    p.tankSize!,
                                  if (!p.isPublished) 'Hidden',
                                ].join(' · '),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Move up',
                                    icon: const Icon(Icons.arrow_upward),
                                    onPressed: _busy || i == 0
                                        ? null
                                        : () => _run(
                                            () => repo.moveProject(all, i, -1),
                                          ),
                                  ),
                                  IconButton(
                                    tooltip: 'Move down',
                                    icon: const Icon(Icons.arrow_downward),
                                    onPressed: _busy || i == all.length - 1
                                        ? null
                                        : () => _run(
                                            () => repo.moveProject(all, i, 1),
                                          ),
                                  ),
                                  IconButton(
                                    tooltip: 'Edit',
                                    icon: const Icon(Icons.edit_outlined),
                                    onPressed: _busy
                                        ? null
                                        : () => _edit(all, existing: p),
                                  ),
                                  IconButton(
                                    tooltip: 'Delete',
                                    icon: const Icon(Icons.delete_outline),
                                    onPressed: _busy ? null : () => _delete(p),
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

class _ProjectDialog extends ConsumerStatefulWidget {
  const _ProjectDialog({this.existing, this.picker});
  final AdminProject? existing;
  final ImagePickerFn? picker;

  @override
  ConsumerState<_ProjectDialog> createState() => _ProjectDialogState();
}

class _ProjectDialogState extends ConsumerState<_ProjectDialog> {
  final _formKey = GlobalKey<FormState>();
  late final ProjectDraft _initial =
      widget.existing?.toDraft() ?? const ProjectDraft();
  late final _title = TextEditingController(text: _initial.title);
  late final _description = TextEditingController(text: _initial.description);
  late final _tank = TextEditingController(text: _initial.tankSize);
  late PortfolioStyle _style = _initial.style;
  late bool _published = _initial.isPublished;
  late String? _image = _initial.imagePath;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _tank.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop(
      ProjectDraft(
        title: _title.text,
        style: _style,
        description: _description.text,
        tankSize: _tank.text,
        imagePath: _image,
        isPublished: _published,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mediaUrl = ref.watch(mediaUrlProvider);
    return AlertDialog(
      title: Text(widget.existing == null ? 'Add project' : 'Edit project'),
      content: SizedBox(
        width: 460,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_image != null)
                  SizedBox(
                    height: 140,
                    child: AppNetworkImage(
                      key: const Key('project-image'),
                      url: mediaUrl(_image!),
                      aspectRatio: 16 / 9,
                      semanticLabel: 'Project photo',
                    ),
                  ),
                Row(
                  children: [
                    AdminImagePicker(
                      bucket: MediaBucket.publicMedia,
                      folder: 'portfolio',
                      label: _image == null ? 'Upload photo' : 'Replace photo',
                      picker: widget.picker,
                      onUploaded: (up) => setState(() => _image = up.path),
                    ),
                    if (_image != null)
                      TextButton(
                        key: const Key('remove-image'),
                        onPressed: () => setState(() => _image = null),
                        child: const Text('Remove'),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('project-title'),
                  controller: _title,
                  decoration: const InputDecoration(labelText: 'Title'),
                  validator: validateProjectTitle,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<PortfolioStyle>(
                  isExpanded: true,
                  key: const Key('project-style'),
                  initialValue: _style,
                  decoration: const InputDecoration(labelText: 'Style'),
                  items: [
                    for (final s in PortfolioStyle.values)
                      DropdownMenuItem(value: s, child: Text(s.label)),
                  ],
                  onChanged: (v) => setState(() => _style = v ?? _style),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('project-tank'),
                  controller: _tank,
                  decoration: const InputDecoration(
                    labelText: 'Tank size (optional, e.g. 4 ft)',
                  ),
                  validator: (v) => validateMaxLength(v, 40),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('project-description'),
                  controller: _description,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Description (optional)',
                  ),
                  validator: (v) => validateMaxLength(v, 2000),
                ),
                SwitchListTile(
                  key: const Key('project-published'),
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
          key: const Key('project-save'),
          onPressed: _submit,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
