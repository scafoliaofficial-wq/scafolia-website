import '../core/text/site_text.dart';

/// Matches the database rule `inquiry_phone_fmt`: optional +, then 7-16 digits,
/// spaces or dashes.
final _phonePattern = RegExp(r'^\+?[0-9 \-]{7,16}$');

/// Returns an error message, or null when [value] is fine.
String? validateCustomerName(String? value) {
  final v = (value ?? '').trim();
  if (v.isEmpty) return tx('form.no_name');
  if (v.length > 100) return tx('form.long_name');
  return null;
}

String? validateCustomerPhone(String? value) {
  final v = (value ?? '').trim();
  if (v.isEmpty) return tx('form.no_phone');
  if (!_phonePattern.hasMatch(v)) {
    return tx('form.bad_phone');
  }
  return null;
}
