import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase_client.dart';
import 'theme_config.dart';
import 'theme_repository.dart';

/// Rows pushed by Supabase Realtime when `site_theme_config` changes.
/// Overridable in tests with a plain stream.
final themeChangesProvider = Provider<Stream<Map<String, dynamic>>>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return client
      .from('site_theme_config')
      .stream(primaryKey: ['id'])
      .eq('id', 1)
      .expand((rows) => rows);
});

/// The live theme: emits the current theme first, then every admin update.
///
/// - The first value always arrives (fallback on failure, see [ThemeRepository]).
/// - A malformed realtime row is ignored; the last good theme stays.
/// - A realtime error is logged and does not end the stream.
final themeConfigProvider = StreamProvider<ThemeConfig>((ref) async* {
  yield await ref.watch(themeRepositoryProvider).fetch();

  final changes = ref.watch(themeChangesProvider);
  await for (final row in changes.handleError(
    (Object e) => debugPrint('Theme realtime error: $e'),
  )) {
    try {
      yield ThemeConfig.fromJson(row);
    } catch (e) {
      debugPrint('Ignoring malformed theme update: $e');
    }
  }
});
