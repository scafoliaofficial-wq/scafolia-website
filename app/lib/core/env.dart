/// Build-time configuration, supplied with `--dart-define`.
///
/// Example:
///   flutter run -d chrome \
///     --dart-define=SUPABASE_URL=https://xxxx.supabase.co \
///     --dart-define=SUPABASE_ANON_KEY=... \
///     --dart-define=WHATSAPP_NUMBER=919876543210
///
/// Only the public anon key belongs here. Never put the service_role key in the app.
class Env {
  const Env._();

  static const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const _supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const _whatsappNumber = String.fromEnvironment('WHATSAPP_NUMBER');

  static String get supabaseUrl => _require('SUPABASE_URL', _supabaseUrl);

  static String get supabaseAnonKey =>
      _require('SUPABASE_ANON_KEY', _supabaseAnonKey);

  /// Digits only, with country code (e.g. 919876543210).
  static String get whatsappNumber =>
      _require('WHATSAPP_NUMBER', _whatsappNumber);

  static String _require(String name, String value) {
    if (value.isEmpty) {
      throw StateError(
        'Missing build-time config "$name". Pass it with '
        '--dart-define=$name=<value> (see .env.example).',
      );
    }
    return value;
  }
}
