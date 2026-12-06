import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase_client.dart';
import 'theme_config.dart';

typedef ThemeRowLoader = Future<Map<String, dynamic>?> Function();

/// Loads the singleton `site_theme_config` row (id = 1).
///
/// The theme must never block the app: any failure (offline, missing row,
/// malformed colors) returns [ThemeConfig.fallback] instead of throwing.
class ThemeRepository {
  ThemeRepository(this._loadRow);

  final ThemeRowLoader _loadRow;

  Future<ThemeConfig> fetch() async {
    try {
      final row = await _loadRow();
      if (row == null) return ThemeConfig.fallback;
      return ThemeConfig.fromJson(row);
    } catch (e) {
      debugPrint('Theme load failed, using fallback: $e');
      return ThemeConfig.fallback;
    }
  }
}

final themeRepositoryProvider = Provider<ThemeRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return ThemeRepository(
    () => client.from('site_theme_config').select().eq('id', 1).maybeSingle(),
  );
});
