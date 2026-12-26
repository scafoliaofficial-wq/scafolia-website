import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/env.dart';

/// Builds `wa.me` links that open a WhatsApp chat with the shop.
class WhatsAppLinkBuilder {
  /// [phone] may contain `+`, spaces, dashes or brackets; only digits are used.
  /// It must include the country code (e.g. 919876543210).
  WhatsAppLinkBuilder({required String phone}) : phone = _cleanPhone(phone);

  final String phone;

  static String _cleanPhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 8 || digits.length > 15) {
      throw ArgumentError.value(
        raw,
        'phone',
        'WhatsApp number must be 8-15 digits including the country code',
      );
    }
    return digits;
  }

  /// A link that opens a chat with the shop, with [text] ready to send.
  String chatUrl(String text) =>
      'https://wa.me/$phone?text=${Uri.encodeComponent(text)}';
}

/// Uses the WHATSAPP_NUMBER build setting. Reading it throws if the setting
/// was not provided.
final whatsAppLinkBuilderProvider = Provider<WhatsAppLinkBuilder>(
  (ref) => WhatsAppLinkBuilder(phone: Env.whatsappNumber),
);
