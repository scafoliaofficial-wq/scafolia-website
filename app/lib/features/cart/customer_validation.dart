/// Matches the database rule `inquiry_phone_fmt`: optional +, then 7-16 digits,
/// spaces or dashes.
final _phonePattern = RegExp(r'^\+?[0-9 \-]{7,16}$');

/// Returns an error message, or null when [value] is fine.
String? validateCustomerName(String? value) {
  final v = (value ?? '').trim();
  if (v.isEmpty) return 'Please enter your name';
  if (v.length > 100) return 'Name is too long';
  return null;
}

String? validateCustomerPhone(String? value) {
  final v = (value ?? '').trim();
  if (v.isEmpty) return 'Please enter your phone number';
  if (!_phonePattern.hasMatch(v)) {
    return 'Enter a valid phone number (digits, optional + at the start)';
  }
  return null;
}
