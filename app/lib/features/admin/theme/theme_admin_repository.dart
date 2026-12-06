import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase_client.dart';
import '../../theme/theme_config.dart';
import 'theme_presets.dart';

class ThemeSaveException implements Exception {
  const ThemeSaveException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Writes the single `site_theme_config` row (id = 1). Open tabs pick the
/// change up through Supabase Realtime, see `themeConfigProvider`.
class ThemeAdminRepository {
  ThemeAdminRepository(this._update);

  /// Updates the row with id 1 and returns how many rows changed.
  final Future<int> Function(Map<String, dynamic> row) _update;

  /// The columns written, snake_case, as the database expects them.
  static Map<String, dynamic> toRow(ThemeConfig c) => {
    'theme_name': c.themeName,
    'primary_color': c.primaryColor,
    'primary_hover': c.primaryHover,
    'accent_color': c.accentColor,
    'surface_color': c.surfaceColor,
    'background_color': c.backgroundColor,
    'text_primary': c.textPrimary,
  };

  Future<void> save(ThemeConfig c) async {
    final colors = [
      c.primaryColor,
      c.primaryHover,
      c.accentColor,
      c.surfaceColor,
      c.backgroundColor,
      c.textPrimary,
    ];
    if (colors.any((v) => normalizeHex(v) == null)) {
      throw const ThemeSaveException(
        'Every color must be a 6-digit hex value like #0284C7.',
      );
    }
    if (c.themeName.trim().isEmpty) {
      throw const ThemeSaveException('The theme needs a name.');
    }
    final int n;
    try {
      n = await _update(
        toRow(
          c.copyWith(
            primaryColor: normalizeHex(c.primaryColor)!,
            primaryHover: normalizeHex(c.primaryHover)!,
            accentColor: normalizeHex(c.accentColor)!,
            surfaceColor: normalizeHex(c.surfaceColor)!,
            backgroundColor: normalizeHex(c.backgroundColor)!,
            textPrimary: normalizeHex(c.textPrimary)!,
            themeName: c.themeName.trim(),
          ),
        ),
      );
    } catch (_) {
      throw const ThemeSaveException(
        'Could not save the theme. Check your connection and try again.',
      );
    }
    if (n == 0) {
      throw const ThemeSaveException(
        'The theme was not saved. You may not be allowed to change it.',
      );
    }
  }
}

final themeAdminRepositoryProvider = Provider<ThemeAdminRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return ThemeAdminRepository((row) async {
    final rows = await client
        .from('site_theme_config')
        .update(row)
        .eq('id', 1)
        .select('id');
    return (rows as List).length;
  });
});
