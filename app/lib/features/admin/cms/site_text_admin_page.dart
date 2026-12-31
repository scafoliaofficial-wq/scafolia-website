import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/text/site_text.dart';
import '../../../core/text/site_text_entries.dart';
import '../../../core/text/site_text_repository.dart';
import '../../../shared/state_views.dart';
import '../../../core/touch_text_menu.dart';

/// The saved wording, read fresh each time the page opens.
final adminSiteTextProvider = FutureProvider.autoDispose<Map<String, String>>(
  (ref) => ref.watch(siteTextRepositoryProvider).load(),
);

/// Typed but not yet published, by key. Lives outside the page so that
/// visiting another admin page does not lose it.
final siteTextDraftsProvider = Provider<Map<String, String>>((ref) => {});

/// `/admin/cms/text`: every text of the public site, grouped by page, with a
/// search. Nothing goes live until Publish.
class SiteTextAdminPage extends ConsumerWidget {
  const SiteTextAdminPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // No form until the saved wording is known, so a failed load can never be
    // published over it.
    return Material(
      type: MaterialType.transparency,
      child: ref
          .watch(adminSiteTextProvider)
          .when(
            loading: () => const LoadingView(),
            error: (_, _) => ErrorView(
              message: 'Could not load the website text.',
              onRetry: () => ref.invalidate(adminSiteTextProvider),
            ),
            data: (saved) => _Editor(saved),
          ),
    );
  }
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor(this.saved);
  final Map<String, String> saved;

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  late Map<String, String> _saved = {...widget.saved};
  late final Map<String, String> _drafts = ref.read(siteTextDraftsProvider);
  final _controllers = <String, TextEditingController>{};
  final _search = TextEditingController();
  bool _saving = false;
  bool _published = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _drafts.removeWhere((k, v) {
      final entry = siteTextByKey[k];
      return entry == null || v.trim() == _live(entry);
    });
  }

  @override
  void dispose() {
    _search.dispose();
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _live(SiteTextEntry e) => _saved[e.key] ?? e.original;
  String _current(SiteTextEntry e) => _drafts[e.key] ?? _live(e);

  TextEditingController _controller(SiteTextEntry e) => _controllers
      .putIfAbsent(e.key, () => TextEditingController(text: _current(e)));

  void _typed(SiteTextEntry e, String value) => setState(() {
    _published = false;
    if (value.trim() == _live(e)) {
      _drafts.remove(e.key);
    } else {
      _drafts[e.key] = value;
    }
  });

  void _useOriginal(SiteTextEntry e) {
    _controller(e).text = e.original;
    _typed(e, e.original);
  }

  void _discard() => setState(() {
    _drafts.clear();
    _error = null;
    for (final MapEntry(:key, :value) in _controllers.entries) {
      value.text = _live(siteTextByKey[key]!);
    }
  });

  Future<void> _publish() async {
    final sending = {..._drafts};
    for (final MapEntry(:key, :value) in sending.entries) {
      final entry = siteTextByKey[key]!;
      final problem = entry.validate(value);
      if (problem != null) {
        setState(() {
          _error = '“${entry.label}”: $problem.';
          _search.text = entry.key; // brings the field into view
        });
        return;
      }
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(siteTextRepositoryProvider).save({
        for (final MapEntry(:key, :value) in sending.entries)
          key: value.trim() == siteTextByKey[key]!.original
              ? null
              : value.trim(),
      });
      final next = {..._saved};
      for (final MapEntry(:key, :value) in sending.entries) {
        if (value.trim() == siteTextByKey[key]!.original) {
          next.remove(key);
        } else {
          next[key] = value.trim();
        }
        _drafts.remove(key);
      }
      _saved = next;
      siteText.apply(next);
      if (!mounted) return;
      // Said in the bar: a snack bar would cover the Publish button.
      _published = true;
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Could not publish. Check your connection and try again. '
              'Your changes are still here.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  List<SiteTextEntry> _matches(SiteTextGroup g, String query) => [
    for (final e in g.entries)
      if ('${g.title}\n${e.label}\n${e.key}\n${e.original}\n${_current(e)}'
          .toLowerCase()
          .contains(query))
        e,
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final query = _search.text.trim().toLowerCase();
    final found = query.isEmpty
        ? const <(SiteTextGroup, List<SiteTextEntry>)>[]
        : [
            for (final g in siteTextGroups)
              if (_matches(g, query) case final m when m.isNotEmpty) (g, m),
          ];

    return Column(
      children: [
        Expanded(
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
                        Expanded(
                          child: Text(
                            'Website text',
                            style: theme.textTheme.headlineSmall,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Change any wording on the website. Search for the words '
                      'you see, or open a section. Words in {curly brackets} '
                      'are filled in for you, so keep them as they are.',
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      contextMenuBuilder: touchTextMenu,
                      key: const Key('text-search'),
                      controller: _search,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: 'Search the website text',
                        prefixIcon: const Icon(Icons.search),
                        border: const OutlineInputBorder(),
                        suffixIcon: query.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Clear search',
                                icon: const Icon(Icons.clear),
                                onPressed: () => setState(_search.clear),
                              ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (query.isEmpty)
                      for (final g in siteTextGroups) _section(g)
                    else if (found.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'Nothing found. Products, projects, plans, reviews '
                          'and the founder’s story have their own admin '
                          'pages.',
                          textAlign: TextAlign.center,
                        ),
                      )
                    else
                      for (final (g, entries) in found) ...[
                        Padding(
                          padding: const EdgeInsets.only(top: 8, bottom: 12),
                          child: Text(
                            g.title,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        for (final e in entries) _field(e),
                      ],
                  ],
                ),
              ),
            ),
          ),
        ),
        if (_drafts.isNotEmpty || _error != null || _published)
          _publishBar(theme),
      ],
    );
  }

  Widget _section(SiteTextGroup g) {
    final changed = g.entries.where((e) => _drafts.containsKey(e.key)).length;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        // Not a PageStorageKey: the fields inside would then read this tile's
        // saved open/closed state as their own scroll position and crash.
        key: ValueKey('text-group-${g.title}'),
        title: Text(g.title),
        subtitle: Text(
          changed == 0
              ? '${g.entries.length} texts'
              : '${g.entries.length} texts, $changed not published',
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        children: [for (final e in g.entries) _field(e)],
      ),
    );
  }

  Widget _field(SiteTextEntry e) {
    final current = _current(e);
    final help = [
      ?e.help,
      if (e.optional && e.help == null) 'Leave empty to hide it.',
      if (_drafts.containsKey(e.key)) 'Not published yet.',
    ].join(' ');
    return Padding(
      key: ValueKey('field-${e.key}'),
      padding: const EdgeInsets.only(bottom: 16),
      child: TextField(
        contextMenuBuilder: touchTextMenu,
        key: Key('text-${e.key}'),
        controller: _controller(e),
        enabled: !_saving,
        minLines: 1,
        maxLines: e.kind == SiteTextKind.paragraph ? 8 : 1,
        onChanged: (v) => _typed(e, v),
        decoration: InputDecoration(
          labelText: e.label,
          border: const OutlineInputBorder(),
          helperText: help.isEmpty ? null : help,
          helperMaxLines: 3,
          errorText: _drafts.containsKey(e.key) ? e.validate(current) : null,
          suffixIcon: current.trim() == e.original
              ? null
              : IconButton(
                  key: Key('original-${e.key}'),
                  tooltip: 'Use the original wording',
                  icon: const Icon(Icons.restore),
                  onPressed: _saving ? null : () => _useOriginal(e),
                ),
        ),
      ),
    );
  }

  Widget _publishBar(ThemeData theme) {
    final n = _drafts.length;
    return Material(
      color: theme.colorScheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              if (_error != null)
                Text(_error!, style: TextStyle(color: theme.colorScheme.error))
              else if (_published && n == 0)
                Semantics(
                  liveRegion: true,
                  child: const Text('Published. The website is updated.'),
                )
              else
                Text(
                  n == 1
                      ? '1 change not on the website yet'
                      : '$n changes not on the website yet',
                ),
              if (n > 0 || _error != null)
                TextButton(
                  key: const Key('discard-text'),
                  onPressed: _saving ? null : _discard,
                  child: const Text('Discard'),
                ),
              if (n > 0)
                FilledButton(
                  key: const Key('publish-text'),
                  onPressed: _saving ? null : _publish,
                  child: Text(_saving ? 'Publishing…' : 'Publish'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
