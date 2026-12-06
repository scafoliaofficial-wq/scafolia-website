import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/core/env.dart';

void main() {
  // No --dart-define is passed during a plain `flutter test`, so these are empty.
  test('missing SUPABASE_URL throws a clear error', () {
    expect(
      () => Env.supabaseUrl,
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          allOf(contains('SUPABASE_URL'), contains('--dart-define')),
        ),
      ),
    );
  });

  test('missing SUPABASE_ANON_KEY and WHATSAPP_NUMBER throw', () {
    expect(() => Env.supabaseAnonKey, throwsStateError);
    expect(() => Env.whatsappNumber, throwsStateError);
  });
}
