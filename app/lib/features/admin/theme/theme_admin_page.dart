import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/state_views.dart';
import '../../theme/build_theme.dart';
import '../../theme/theme_config.dart';
import '../../theme/theme_provider.dart';
import 'contrast.dart';
import 'theme_admin_repository.dart';
import 'theme_presets.dart';

/// `/admin/theme`: pick one of the preset palettes and see it on a preview.
/// Nothing is applied to the live site until the palette is saved.
class ThemeAdminPage extends ConsumerStatefulWidget {
  const ThemeAdminPage({super.key});

  @override
  ConsumerState<ThemeAdminPage> createState() => _ThemeAdminPageState();
}

/// One editable color of the palette.
class _Slot {
  const _Slot(this.id, this.label, this.read, this.write);
  final String id;
  final String label;
  final String Function(ThemeConfig) read;
  final ThemeConfig Function(ThemeConfig, String) write;
}

final _slots = <_Slot>[
  _Slot(
    'primary',
    'Primary',
    (c) => c.primaryColor,
    (c, v) => c.copyWith(primaryColor: v),
  ),
  _Slot(
    'hover',
    'Primary hover',
    (c) => c.primaryHover,
    (c, v) => c.copyWith(primaryHover: v),
  ),
  _Slot(
    'accent',
    'Accent',
    (c) => c.accentColor,
    (c, v) => c.copyWith(accentColor: v),
  ),
  _Slot(
    'surface',
    'Surface (cards)',
    (c) => c.surfaceColor,
    (c, v) => c.copyWith(surfaceColor: v),
  ),
  _Slot(
    'background',
    'Background',
    (c) => c.backgroundColor,
    (c, v) => c.copyWith(backgroundColor: v),
  ),
  _Slot(
    'text',
    'Text',
    (c) => c.textPrimary,
    (c, v) => c.copyWith(textPrimary: v),
  ),
];

class _ThemeAdminPageState extends ConsumerState<ThemeAdminPage> {
  ThemeConfig? _draft; // null until the admin picks or edits something
  final _controllers = <String, TextEditingController>{};
  final _errors = <String, String?>{};

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _controller(_Slot s, ThemeConfig initial) =>
      _controllers.putIfAbsent(
        s.id,
        () => TextEditingController(text: s.read(initial)),
      );

  /// Fills every field from [c] and clears errors (after a preset or discard).
  void _loadFields(ThemeConfig c) {
    for (final s in _slots) {
      _controllers[s.id]?.text = s.read(c);
    }
    _errors.clear();
  }

  void _pickPreset(ThemeConfig p) => setState(() {
    _draft = p;
    _loadFields(p);
  });

  void _discard(ThemeConfig live) => setState(() {
    _draft = null;
    _loadFields(live);
  });

  /// A color field changed: valid input updates the preview, invalid input
  /// shows an error and leaves the last good color in the preview.
  void _edit(_Slot s, String text, ThemeConfig base) {
    final hex = normalizeHex(text);
    setState(() {
      _errors[s.id] = validateHex(text);
      if (hex != null) {
        final next = s.write(_draft ?? base, hex);
        _draft = next.copyWith(
          themeName: presetFor(next)?.themeName ?? 'Custom',
        );
      }
    });
  }

  bool get _hasErrors => _errors.values.any((e) => e != null);
  bool _saving = false;

  Future<void> _save(ThemeConfig draft) async {
    if (_saving || _hasErrors) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Apply the ${draft.themeName} theme?'),
        content: const Text(
          'This changes the look of the live site for every visitor right away.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('save-confirm'),
            onPressed: () => Navigator.of(c).pop(true),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(themeAdminRepositoryProvider).save(draft);
      // Reload the live theme now; other tabs get it through Realtime.
      ref.invalidate(themeConfigProvider);
      if (mounted) setState(() => _draft = null);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Theme saved. Open tabs update automatically.'),
        ),
      );
    } on ThemeSaveException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final liveAsync = ref.watch(themeConfigProvider);
    // Wait for the real theme: starting from the built-in fallback would
    // fill the colour fields with the wrong values.
    if (liveAsync.value == null && liveAsync.isLoading) {
      return const LoadingView();
    }
    final live = liveAsync.value ?? ThemeConfig.fallback;
    final draft = _draft ?? live;
    final theme = Theme.of(context);
    final livePreset = presetFor(live);
    final draftPreset = presetFor(draft);
    final changed = _draft != null && !sameColors(_draft!, live);

    return Material(
      type: MaterialType.transparency,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Theme', style: theme.textTheme.headlineSmall),
                const SizedBox(height: 4),
                Text(
                  'Live site: ${livePreset?.themeName ?? 'Custom'}',
                  key: const Key('live-theme'),
                ),
                const SizedBox(height: 16),
                Text('Preset palettes', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final p in themePresets)
                      _PresetCard(
                        preset: p,
                        selected: draftPreset?.themeName == p.themeName,
                        onTap: () => _pickPreset(p),
                      ),
                  ],
                ),
                const SizedBox(height: 24),
                Text('Custom colors', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final s in _slots)
                      SizedBox(
                        width: 200,
                        child: TextField(
                          key: Key('hex-${s.id}'),
                          controller: _controller(s, live),
                          autocorrect: false,
                          maxLength: 7,
                          decoration: InputDecoration(
                            labelText: s.label,
                            counterText: '',
                            errorText: _errors[s.id],
                            prefixIcon: _Swatch(hex: s.read(draft)),
                          ),
                          onChanged: (v) => _edit(s, v, live),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Text('Preview', style: theme.textTheme.titleMedium),
                    const SizedBox(width: 12),
                    Text(
                      changed
                          ? '${draft.themeName} (not saved yet)'
                          : draftPreset?.themeName ?? 'Custom',
                      key: const Key('draft-name'),
                    ),
                    const Spacer(),
                    if (changed)
                      TextButton(
                        key: const Key('discard'),
                        onPressed: () => _discard(live),
                        child: const Text('Discard changes'),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                ThemePreview(config: draft),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton(
                    key: const Key('save-theme'),
                    onPressed: changed && !_hasErrors && !_saving
                        ? () => _save(draft)
                        : null,
                    child: Text(_saving ? 'Saving…' : 'Save theme'),
                  ),
                ),
                const SizedBox(height: 12),
                _ContrastReport(checks: checkContrast(draft)),
                if (_hasErrors)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Some colors are not valid. The preview still shows the last valid color for each.',
                      key: Key('hex-errors'),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Lists every low-contrast pair as a warning, or confirms they are fine.
/// A warning never blocks saving; the admin decides.
class _ContrastReport extends StatelessWidget {
  const _ContrastReport({required this.checks});
  final List<ContrastCheck> checks;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final failing = checks.where((c) => !c.passes).toList();
    if (failing.isEmpty) {
      return Row(
        key: const Key('contrast-ok'),
        children: [
          Icon(Icons.check_circle_outline, size: 18, color: scheme.primary),
          const SizedBox(width: 8),
          const Expanded(child: Text('Contrast looks readable.')),
        ],
      );
    }
    return Card(
      key: const Key('contrast-warning'),
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  size: 20,
                  color: scheme.onErrorContainer,
                ),
                const SizedBox(width: 8),
                Text(
                  'Low contrast may be hard to read',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: scheme.onErrorContainer,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            for (final c in failing)
              Text(
                '• ${c.label}: ${c.ratioText} (needs at least ${c.minimum.toStringAsFixed(c.minimum == c.minimum.roundToDouble() ? 0 : 1)}:1)',
                key: Key('contrast-${c.label}'),
                style: TextStyle(color: scheme.onErrorContainer),
              ),
          ],
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.hex});
  final String hex;

  @override
  Widget build(BuildContext context) {
    final c = normalizeHex(hex);
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Container(
        key: Key('swatch-$hex'),
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          color: c == null ? null : parseHexColor(c),
          shape: BoxShape.circle,
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
      ),
    );
  }
}

class _PresetCard extends StatelessWidget {
  const _PresetCard({
    required this.preset,
    required this.selected,
    required this.onTap,
  });

  final ThemeConfig preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = [
      preset.primaryColor,
      preset.primaryHover,
      preset.accentColor,
      preset.surfaceColor,
      preset.backgroundColor,
      preset.textPrimary,
    ];
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: '${preset.themeName} palette${selected ? ', selected' : ''}',
      child: InkWell(
        key: Key('preset-${preset.themeName}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 168,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? scheme.primary : scheme.outlineVariant,
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      preset.themeName,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  if (selected)
                    Icon(Icons.check_circle, size: 18, color: scheme.primary),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (final c in colors)
                    Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: parseHexColor(c),
                        shape: BoxShape.circle,
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A small mock page drawn with [config]'s colors, using real widgets so it
/// looks the way the site will.
class ThemePreview extends StatelessWidget {
  const ThemePreview({super.key, required this.config});
  final ThemeConfig config;

  @override
  Widget build(BuildContext context) {
    final ThemeData data;
    try {
      data = buildThemeData(config);
    } on FormatException {
      return const Text(
        'Preview unavailable: a color is not valid.',
        key: Key('preview-invalid'),
      );
    }
    return Theme(
      data: data,
      child: Builder(
        builder: (context) {
          final t = Theme.of(context);
          return Container(
            key: const Key('theme-preview'),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: t.scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.black12),
            ),
            child: Card(
              color: t.colorScheme.surface,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ScaFolia',
                      style: t.textTheme.titleLarge?.copyWith(
                        color: t.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Healthy fish, beautiful tanks.',
                      style: TextStyle(color: t.colorScheme.onSurface),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        FilledButton(
                          onPressed: () {},
                          child: const Text('Request a quote'),
                        ),
                        OutlinedButton(
                          onPressed: () {},
                          child: const Text('View catalog'),
                        ),
                        Chip(
                          label: const Text('New arrival'),
                          backgroundColor: t.colorScheme.secondary,
                          labelStyle: TextStyle(
                            color: t.colorScheme.onSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
