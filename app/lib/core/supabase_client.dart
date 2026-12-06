import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The single Supabase client. Requires `Supabase.initialize` (see main.dart).
///
/// Repositories depend on this provider rather than `Supabase.instance`, so
/// tests can override it with a fake:
///   ProviderScope(overrides: [supabaseClientProvider.overrideWithValue(fake)])
final supabaseClientProvider = Provider<SupabaseClient>(
  (ref) => Supabase.instance.client,
);
