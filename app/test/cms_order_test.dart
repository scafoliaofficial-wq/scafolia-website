import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/core/supabase_client.dart';
import 'package:goldfish_aquarium/features/admin/cms/admin_cms_repository.dart';
import 'package:goldfish_aquarium/features/cms/cms_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Checks the real queries: Supabase sorts descending unless told otherwise,
/// which once made every move in the admin turn the list upside down.
void main() {
  test('the admin and the public site both read lists first to last', () async {
    final urls = <Uri>[];
    final client = SupabaseClient(
      'https://example.supabase.co',
      'test-key',
      httpClient: MockClient((request) async {
        urls.add(request.url);
        return http.Response(
          '[]',
          200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    addTearDown(client.dispose);
    final container = ProviderContainer(
      overrides: [supabaseClientProvider.overrideWithValue(client)],
    );
    addTearDown(container.dispose);

    final admin = container.read(adminCmsRepositoryProvider);
    await admin.projects();
    await admin.tiers();
    final public = container.read(cmsRepositoryProvider);
    await public.portfolio();
    await public.amcTiers();

    expect(urls, hasLength(4));
    for (final url in urls) {
      expect(
        url.queryParameters['order'],
        'sort_order.asc.nullslast,id.asc.nullslast',
      );
    }
  });
}
