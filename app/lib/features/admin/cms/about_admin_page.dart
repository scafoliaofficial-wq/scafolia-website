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

/// `/admin/cms/about`: founder profile, milestones (counters) and press
/// highlights, as shown on the public About page.
class AboutAdminPage extends ConsumerWidget {
  const AboutAdminPage({super.key, this.picker});

  /// Replaceable in tests; defaults to the browser file dialog.
  final ImagePickerFn? picker;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Material(
      type: MaterialType.transparency,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Back to content',
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () => context.go('/admin/cms'),
                    ),
                    Text(
                      'About page',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _FounderSection(picker: picker),
                const Divider(height: 48),
                const _MilestonesSection(),
                const Divider(height: 48),
                const _PressSection(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void _toast(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

Future<bool> _confirmDelete(BuildContext context, String what) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text('Delete $what?'),
      content: const Text('This cannot be undone.'),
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
  return ok == true;
}

// ---------------------------------------------------------------- founder

class _FounderSection extends ConsumerWidget {
  const _FounderSection({this.picker});
  final ImagePickerFn? picker;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final founder = ref.watch(adminFounderProvider);
    return founder.when(
      loading: () => const SizedBox(height: 160, child: LoadingView()),
      error: (_, _) => SizedBox(
        height: 160,
        child: ErrorView(
          message: 'Could not load the founder profile.',
          onRetry: () => ref.invalidate(adminFounderProvider),
        ),
      ),
      data: (d) => _FounderForm(initial: d, picker: picker),
    );
  }
}

class _FounderForm extends ConsumerStatefulWidget {
  const _FounderForm({required this.initial, this.picker});
  final FounderDraft initial;
  final ImagePickerFn? picker;

  @override
  ConsumerState<_FounderForm> createState() => _FounderFormState();
}

class _FounderFormState extends ConsumerState<_FounderForm> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initial.name);
  late final _headline = TextEditingController(text: widget.initial.headline);
  late final _bio = TextEditingController(text: widget.initial.bio);
  late final _credentials = TextEditingController(
    text: widget.initial.credentials,
  );
  late String? _photo = widget.initial.photoPath;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _headline.dispose();
    _bio.dispose();
    _credentials.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(adminCmsRepositoryProvider)
          .saveFounder(
            FounderDraft(
              name: _name.text,
              headline: _headline.text,
              bio: _bio.text,
              credentials: _credentials.text,
              photoPath: _photo,
            ),
          );
      refreshPublicAbout(ref);
      if (mounted) _toast(context, 'Founder profile saved.');
    } on CmsAdminException catch (e) {
      if (mounted) _toast(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mediaUrl = ref.watch(mediaUrlProvider);
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Founder', style: theme.textTheme.titleLarge),
          const SizedBox(height: 12),
          if (_photo != null)
            Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: 140,
                child: AppNetworkImage(
                  key: const Key('founder-photo'),
                  url: mediaUrl(_photo!),
                  aspectRatio: 1,
                  semanticLabel: 'Founder photo',
                ),
              ),
            ),
          Row(
            children: [
              AdminImagePicker(
                bucket: MediaBucket.publicMedia,
                folder: 'cms',
                label: _photo == null ? 'Upload photo' : 'Replace photo',
                picker: widget.picker,
                onUploaded: (up) => setState(() => _photo = up.path),
              ),
              if (_photo != null)
                TextButton(
                  key: const Key('remove-photo'),
                  onPressed: () => setState(() => _photo = null),
                  child: const Text('Remove photo'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('founder-name'),
            controller: _name,
            decoration: const InputDecoration(labelText: 'Name'),
            validator: validateFounderName,
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('founder-headline'),
            controller: _headline,
            decoration: const InputDecoration(labelText: 'Headline (optional)'),
            validator: (v) => validateMaxLength(v, 150),
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('founder-bio'),
            controller: _bio,
            maxLines: 6,
            decoration: const InputDecoration(labelText: 'Bio (optional)'),
            validator: (v) => validateMaxLength(v, 4000),
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('founder-credentials'),
            controller: _credentials,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Credentials (optional)',
            ),
            validator: (v) => validateMaxLength(v, 500),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(
              key: const Key('founder-save'),
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving…' : 'Save founder profile'),
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------- milestones

class _MilestonesSection extends ConsumerStatefulWidget {
  const _MilestonesSection();

  @override
  ConsumerState<_MilestonesSection> createState() => _MilestonesSectionState();
}

class _MilestonesSectionState extends ConsumerState<_MilestonesSection> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, [String? done]) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (done != null && mounted) _toast(context, done);
    } on CmsAdminException catch (e) {
      if (mounted) _toast(context, e.message);
    } finally {
      ref.invalidate(adminMilestonesProvider);
      refreshPublicAbout(ref);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit(
    List<AdminMilestone> all, {
    AdminMilestone? existing,
  }) async {
    final res = await showDialog<({String label, int value, String suffix})>(
      context: context,
      builder: (_) => _MilestoneDialog(existing: existing),
    );
    if (res == null) return;
    final repo = ref.read(adminCmsRepositoryProvider);
    await _run(
      () => existing == null
          ? repo.addMilestone(
              res.label,
              res.value,
              res.suffix,
              sortOrder: all.isEmpty
                  ? 0
                  : all
                            .map((m) => m.sortOrder)
                            .reduce((a, b) => a > b ? a : b) +
                        1,
            )
          : repo.updateMilestone(existing.id, res.label, res.value, res.suffix),
      'Milestone saved.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(adminMilestonesProvider);
    final repo = ref.read(adminCmsRepositoryProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Milestones',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            list.maybeWhen(
              data: (all) => FilledButton.icon(
                key: const Key('add-milestone'),
                icon: const Icon(Icons.add),
                label: const Text('Add milestone'),
                onPressed: _busy ? null : () => _edit(all),
              ),
              orElse: () => const SizedBox.shrink(),
            ),
          ],
        ),
        const SizedBox(height: 8),
        list.when(
          loading: () => const SizedBox(height: 100, child: LoadingView()),
          error: (_, _) => SizedBox(
            height: 140,
            child: ErrorView(
              message: 'Could not load milestones.',
              onRetry: () => ref.invalidate(adminMilestonesProvider),
            ),
          ),
          data: (all) => all.isEmpty
              ? const Text('No milestones yet.', key: Key('no-milestones'))
              : Card(
                  child: Column(
                    children: [
                      for (var i = 0; i < all.length; i++)
                        ListTile(
                          key: Key('milestone-${all[i].id}'),
                          title: Text(
                            '${all[i].value}${all[i].suffix} ${all[i].label}',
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
                                        () => repo.moveMilestone(all, i, -1),
                                      ),
                              ),
                              IconButton(
                                tooltip: 'Move down',
                                icon: const Icon(Icons.arrow_downward),
                                onPressed: _busy || i == all.length - 1
                                    ? null
                                    : () => _run(
                                        () => repo.moveMilestone(all, i, 1),
                                      ),
                              ),
                              IconButton(
                                tooltip: 'Edit',
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: _busy
                                    ? null
                                    : () => _edit(all, existing: all[i]),
                              ),
                              IconButton(
                                tooltip: 'Delete',
                                icon: const Icon(Icons.delete_outline),
                                onPressed: _busy
                                    ? null
                                    : () async {
                                        if (await _confirmDelete(
                                          context,
                                          'this milestone',
                                        )) {
                                          await _run(
                                            () =>
                                                repo.deleteMilestone(all[i].id),
                                            'Milestone deleted.',
                                          );
                                        }
                                      },
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class _MilestoneDialog extends StatefulWidget {
  const _MilestoneDialog({this.existing});
  final AdminMilestone? existing;

  @override
  State<_MilestoneDialog> createState() => _MilestoneDialogState();
}

class _MilestoneDialogState extends State<_MilestoneDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _label = TextEditingController(text: widget.existing?.label ?? '');
  late final _value = TextEditingController(
    text: widget.existing == null ? '' : '${widget.existing!.value}',
  );
  late final _suffix = TextEditingController(
    text: widget.existing?.suffix ?? '+',
  );

  @override
  void dispose() {
    _label.dispose();
    _value.dispose();
    _suffix.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop((
      label: _label.text.trim(),
      value: int.parse(_value.text.trim()),
      suffix: _suffix.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'Add milestone' : 'Edit milestone'),
      content: SizedBox(
        width: 380,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                key: const Key('milestone-label'),
                controller: _label,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Label (e.g. Tanks built)',
                ),
                validator: validateMilestoneLabel,
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('milestone-value'),
                controller: _value,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Number'),
                validator: validateMilestoneValue,
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('milestone-suffix'),
                controller: _suffix,
                decoration: const InputDecoration(labelText: 'Suffix (e.g. +)'),
                validator: validateMilestoneSuffix,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('milestone-save'),
          onPressed: _submit,
          child: const Text('Save'),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------ press

class _PressSection extends ConsumerStatefulWidget {
  const _PressSection();

  @override
  ConsumerState<_PressSection> createState() => _PressSectionState();
}

class _PressSectionState extends ConsumerState<_PressSection> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, [String? done]) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (done != null && mounted) _toast(context, done);
    } on CmsAdminException catch (e) {
      if (mounted) _toast(context, e.message);
    } finally {
      ref.invalidate(adminPressProvider);
      refreshPublicAbout(ref);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit(List<AdminPress> all, {AdminPress? existing}) async {
    final res =
        await showDialog<
          ({String title, String source, String url, String date})
        >(
          context: context,
          builder: (_) => _PressDialog(existing: existing),
        );
    if (res == null) return;
    final repo = ref.read(adminCmsRepositoryProvider);
    await _run(
      () => existing == null
          ? repo.addPress(
              res.title,
              res.source,
              res.url,
              res.date,
              sortOrder: all.isEmpty
                  ? 0
                  : all
                            .map((p) => p.sortOrder)
                            .reduce((a, b) => a > b ? a : b) +
                        1,
            )
          : repo.updatePress(
              existing.id,
              res.title,
              res.source,
              res.url,
              res.date,
            ),
      'Press highlight saved.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(adminPressProvider);
    final repo = ref.read(adminCmsRepositoryProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Press highlights',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            list.maybeWhen(
              data: (all) => FilledButton.icon(
                key: const Key('add-press'),
                icon: const Icon(Icons.add),
                label: const Text('Add highlight'),
                onPressed: _busy ? null : () => _edit(all),
              ),
              orElse: () => const SizedBox.shrink(),
            ),
          ],
        ),
        const SizedBox(height: 8),
        list.when(
          loading: () => const SizedBox(height: 100, child: LoadingView()),
          error: (_, _) => SizedBox(
            height: 140,
            child: ErrorView(
              message: 'Could not load press highlights.',
              onRetry: () => ref.invalidate(adminPressProvider),
            ),
          ),
          data: (all) => all.isEmpty
              ? const Text('No press highlights yet.', key: Key('no-press'))
              : Card(
                  child: Column(
                    children: [
                      for (var i = 0; i < all.length; i++)
                        ListTile(
                          key: Key('press-${all[i].id}'),
                          title: Text(all[i].title),
                          subtitle: Text(
                            [
                              if ((all[i].source ?? '').isNotEmpty)
                                all[i].source!,
                              if (all[i].publishedOn != null)
                                all[i].publishedOn!.toIso8601String().substring(
                                  0,
                                  10,
                                ),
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
                                        () => repo.movePress(all, i, -1),
                                      ),
                              ),
                              IconButton(
                                tooltip: 'Move down',
                                icon: const Icon(Icons.arrow_downward),
                                onPressed: _busy || i == all.length - 1
                                    ? null
                                    : () =>
                                          _run(() => repo.movePress(all, i, 1)),
                              ),
                              IconButton(
                                tooltip: 'Edit',
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: _busy
                                    ? null
                                    : () => _edit(all, existing: all[i]),
                              ),
                              IconButton(
                                tooltip: 'Delete',
                                icon: const Icon(Icons.delete_outline),
                                onPressed: _busy
                                    ? null
                                    : () async {
                                        if (await _confirmDelete(
                                          context,
                                          'this press highlight',
                                        )) {
                                          await _run(
                                            () => repo.deletePress(all[i].id),
                                            'Press highlight deleted.',
                                          );
                                        }
                                      },
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class _PressDialog extends StatefulWidget {
  const _PressDialog({this.existing});
  final AdminPress? existing;

  @override
  State<_PressDialog> createState() => _PressDialogState();
}

class _PressDialogState extends State<_PressDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.existing?.title ?? '');
  late final _source = TextEditingController(
    text: widget.existing?.source ?? '',
  );
  late final _url = TextEditingController(text: widget.existing?.url ?? '');
  late final _date = TextEditingController(
    text:
        widget.existing?.publishedOn?.toIso8601String().substring(0, 10) ?? '',
  );

  @override
  void dispose() {
    _title.dispose();
    _source.dispose();
    _url.dispose();
    _date.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop((
      title: _title.text,
      source: _source.text,
      url: _url.text,
      date: _date.text,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.existing == null
            ? 'Add press highlight'
            : 'Edit press highlight',
      ),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  key: const Key('press-title'),
                  controller: _title,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Title'),
                  validator: validatePressTitle,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('press-source'),
                  controller: _source,
                  decoration: const InputDecoration(
                    labelText: 'Source (optional)',
                  ),
                  validator: (v) => validateMaxLength(v, 100),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('press-url'),
                  controller: _url,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'Link (optional)',
                  ),
                  validator: validatePressUrl,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('press-date'),
                  controller: _date,
                  decoration: const InputDecoration(
                    labelText: 'Date (optional, YYYY-MM-DD)',
                  ),
                  validator: validatePressDate,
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
          key: const Key('press-save'),
          onPressed: _submit,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
