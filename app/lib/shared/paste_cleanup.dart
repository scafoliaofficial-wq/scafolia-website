import 'package:flutter/services.dart';

/// Tidies numbers as they arrive in a field, so that one pasted from a message
/// or the contacts app is accepted like a typed one.
class _Cleanup extends TextInputFormatter {
  const _Cleanup(this.clean);

  final String Function(String text) clean;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = clean(newValue.text);
    if (text == newValue.text) return newValue;
    final end = newValue.selection.extentOffset;
    final cursor = end < 0
        ? text.length
        : clean(newValue.text.substring(0, end)).length;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(
        offset: cursor > text.length ? text.length : cursor,
      ),
    );
  }
}

/// Characters copied along with a number that nobody can see.
final _invisible = RegExp('[\u200B-\u200F\u202A-\u202E\u2060-\u2069\uFEFF]');
final _oddSpace = RegExp('[\u00A0\u2000-\u200A\u202F\t]');
final _oddDash = RegExp('[\u2010-\u2015\u2212]');
final _priceExtras = RegExp(r'₹|\bRs\.?|\bINR\b|/-|,', caseSensitive: false);

/// `(+91) 98765‑43210` becomes `+91 98765-43210`.
String cleanPhone(String text) => text
    .replaceAll(_invisible, '')
    .replaceAll(_oddSpace, ' ')
    .replaceAll(_oddDash, '-')
    .replaceAll(RegExp('[().]'), '');

/// `₹1,500/-` becomes `1500`.
/// A space between two numbers stays, so that they are refused, not joined.
String cleanPrice(String text) =>
    text.replaceAll(_invisible, '').replaceAll(_priceExtras, '').trim();

const phoneInput = <TextInputFormatter>[_Cleanup(cleanPhone)];
const priceInput = <TextInputFormatter>[_Cleanup(cleanPrice)];
