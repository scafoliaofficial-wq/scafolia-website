import '../../theme/theme_config.dart';

/// The ready-made palettes the admin can start from. Names are what
/// `site_theme_config.theme_name` stores. Forest matches the seed row.
const themePresets = <ThemeConfig>[
  ThemeConfig(
    themeName: 'Ocean',
    primaryColor: '#0284C7',
    primaryHover: '#0369A1',
    accentColor: '#F59E0B',
    surfaceColor: '#FFFFFF',
    backgroundColor: '#F8FAFC',
    textPrimary: '#0F172A',
  ),
  ThemeConfig(
    themeName: 'Koi',
    primaryColor: '#DC2626',
    primaryHover: '#B91C1C',
    accentColor: '#F97316',
    surfaceColor: '#FFFFFF',
    backgroundColor: '#FFF7ED',
    textPrimary: '#431407',
  ),
  ThemeConfig(
    themeName: 'Forest',
    primaryColor: '#15803D',
    primaryHover: '#166534',
    accentColor: '#CA8A04',
    surfaceColor: '#FFFFFF',
    backgroundColor: '#F0FDF4',
    textPrimary: '#14532D',
  ),
  ThemeConfig(
    themeName: 'Midnight',
    primaryColor: '#38BDF8',
    primaryHover: '#7DD3FC',
    accentColor: '#FBBF24',
    surfaceColor: '#1E293B',
    backgroundColor: '#0F172A',
    textPrimary: '#F1F5F9',
  ),
  ThemeConfig(
    themeName: 'Coral',
    primaryColor: '#E11D48',
    primaryHover: '#BE123C',
    accentColor: '#0D9488',
    surfaceColor: '#FFFFFF',
    backgroundColor: '#FFF1F2',
    textPrimary: '#4C0519',
  ),
];

/// True when every color of [a] and [b] is the same (case does not matter).
/// The name and update time are ignored.
bool sameColors(ThemeConfig a, ThemeConfig b) =>
    a.primaryColor.toUpperCase() == b.primaryColor.toUpperCase() &&
    a.primaryHover.toUpperCase() == b.primaryHover.toUpperCase() &&
    a.accentColor.toUpperCase() == b.accentColor.toUpperCase() &&
    a.surfaceColor.toUpperCase() == b.surfaceColor.toUpperCase() &&
    a.backgroundColor.toUpperCase() == b.backgroundColor.toUpperCase() &&
    a.textPrimary.toUpperCase() == b.textPrimary.toUpperCase();

/// The preset whose colors [c] uses, or null for a custom palette.
ThemeConfig? presetFor(ThemeConfig c) {
  for (final p in themePresets) {
    if (sameColors(p, c)) return p;
  }
  return null;
}

final _hexPattern = RegExp(r'^#?([0-9A-Fa-f]{6})$');

/// `#RRGGBB` (upper case) from what the admin typed, or null if it is not a
/// 6-digit hex color. The leading `#` is optional.
String? normalizeHex(String input) {
  final m = _hexPattern.firstMatch(input.trim());
  return m == null ? null : '#${m.group(1)!.toUpperCase()}';
}

/// Error text for a color field, or null when [value] is fine.
String? validateHex(String? value) {
  final v = (value ?? '').trim();
  if (v.isEmpty) return 'Enter a color, like #0284C7';
  if (normalizeHex(v) == null) return 'Use 6 hex digits, like #0284C7';
  return null;
}
