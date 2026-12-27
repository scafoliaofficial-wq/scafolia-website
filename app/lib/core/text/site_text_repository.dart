import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../supabase_client.dart';
import 'site_text.dart';

/// Reads and writes the `site_text` table. Functions are injected so tests
/// stay offline.
class SiteTextRepository {
  SiteTextRepository({required this.fetch, this.upsert, this.delete});

  final Future<List<Map<String, dynamic>>> Function() fetch;
  final Future<void> Function(List<Map<String, dynamic>> rows)? upsert;
  final Future<void> Function(List<String> keys)? delete;

  Future<Map<String, String>> load() async => {
    for (final r in await fetch()) r['key'] as String: r['value'] as String,
  };

  /// Saves [changes]; a null value goes back to the original wording.
  Future<void> save(Map<String, String?> changes) async {
    final rows = [
      for (final e in changes.entries)
        if (e.value != null) {'key': e.key, 'value': e.value},
    ];
    final removed = [
      for (final e in changes.entries)
        if (e.value == null) e.key,
    ];
    if (rows.isNotEmpty) await upsert!(rows);
    if (removed.isNotEmpty) await delete!(removed);
  }
}

final siteTextRepositoryProvider = Provider<SiteTextRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return SiteTextRepository(
    fetch: () async => List<Map<String, dynamic>>.from(
      await client.from('site_text').select('key, value'),
    ),
    upsert: (rows) async {
      await client.from('site_text').upsert(rows);
    },
    delete: (keys) async {
      await client.from('site_text').delete().inFilter('key', keys);
    },
  );
});

/// Loads the admin's wording into [siteText]. Never throws: if it cannot be
/// read, the site shows its original wording.
Future<void> loadSiteText(SiteTextRepository repository) async {
  try {
    siteText.apply(await repository.load());
  } catch (_) {}
}
