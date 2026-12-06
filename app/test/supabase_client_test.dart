import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/core/supabase_client.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('client provider can be overridden in tests', () {
    final fake = SupabaseClient('https://example.supabase.co', 'test-key');
    addTearDown(fake.dispose);

    final container = ProviderContainer(
      overrides: [supabaseClientProvider.overrideWithValue(fake)],
    );
    addTearDown(container.dispose);

    expect(container.read(supabaseClientProvider), same(fake));
  });
}
