import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/env.dart';
import '../../core/format.dart';
import 'cart_item.dart';

/// Longest link we will produce. Browsers, chat apps and WhatsApp itself get
/// unreliable with URLs much past this; longer orders are shortened.
const int maxWhatsAppUrlLength = 2000;

const _shopName = 'ScaFolia';
const _maxNameLength = 60;
const _maxItemNameLength = 80;

/// A prepared WhatsApp order.
class WhatsAppMessage {
  const WhatsAppMessage({
    required this.text,
    required this.fullText,
    required this.url,
    required this.itemsShown,
    required this.itemsTotal,
  });

  /// The plain message text (what the customer sees in WhatsApp). Shortened
  /// when [truncated].
  final String text;

  /// The whole order as text, never shortened. Used for the shop's own record.
  final String fullText;

  /// `https://wa.me/<number>?text=<encoded text>`.
  final String url;
  final int itemsShown;
  final int itemsTotal;

  /// True when the order was too long for one link and some lines were left off.
  bool get truncated => itemsShown < itemsTotal;
}

/// Builds `wa.me` links that open WhatsApp with the order already typed.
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

  /// The `wa.me` link for [cart]. See [compose] for details.
  String build(List<CartItem> cart, {String? customerName}) =>
      compose(cart, customerName: customerName).url;

  /// Builds the message and link. If the full order would make the link longer
  /// than [maxWhatsAppUrlLength], trailing lines are dropped and a note says
  /// how many; check [WhatsAppMessage.truncated].
  WhatsAppMessage compose(List<CartItem> cart, {String? customerName}) {
    if (cart.isEmpty) {
      throw ArgumentError('Cannot build an order link for an empty cart');
    }

    final lines = [for (var i = 0; i < cart.length; i++) _line(i + 1, cart[i])];
    final name = _cleanText(customerName ?? '', _maxNameLength);

    String textFor(int shown) {
      final dropped = lines.length - shown;
      return [
        'Hello! I would like to order from $_shopName.',
        if (name.isNotEmpty) 'Name: $name',
        '',
        ...lines.take(shown),
        if (dropped > 0)
          '...and $dropped more item${dropped == 1 ? '' : 's'} not shown here. '
              'Please ask me for the rest of my list.',
        '',
        _totalLine(cart),
        '',
        'Please confirm availability and the final price. Thank you!',
      ].join('\n');
    }

    String urlFor(String text) =>
        'https://wa.me/$phone?text=${Uri.encodeComponent(text)}';

    var shown = lines.length;
    final fullText = textFor(shown);
    var text = fullText;
    var url = urlFor(text);
    while (url.length > maxWhatsAppUrlLength && shown > 1) {
      shown--;
      text = textFor(shown);
      url = urlFor(text);
    }
    return WhatsAppMessage(
      text: text,
      fullText: fullText,
      url: url,
      itemsShown: shown,
      itemsTotal: lines.length,
    );
  }

  String _line(int n, CartItem item) {
    final label = StringBuffer(_cleanText(item.name, _maxItemNameLength));
    final variant = _cleanText(item.variantLabel ?? '', 40);
    if (variant.isNotEmpty) label.write(' ($variant)');
    final price = item.lineTotal == null
        ? 'Price on request'
        : formatInr(item.lineTotal!);
    return '$n. $label x${item.quantity} - $price';
  }

  String _totalLine(List<CartItem> cart) {
    final anyPriced = cart.any((i) => i.isPriced);
    final unpriced = hasUnpricedLines(cart);
    if (!anyPriced) return 'Total: to be confirmed (price on request)';
    final subtotal = formatInr(cartSubtotal(cart));
    return unpriced
        ? 'Subtotal: $subtotal (not including price-on-request items)'
        : 'Total: $subtotal';
  }

  /// One line of plain text: control characters and runs of whitespace (which
  /// includes newlines) become single spaces, so a name cannot add fake lines
  /// to the message. Cut to [max] characters.
  static String _cleanText(String s, int max) {
    final cleaned = s.replaceAll(RegExp(r'[\x00-\x1F\x7F\s]+'), ' ').trim();
    if (cleaned.length <= max) return cleaned;
    return '${cleaned.substring(0, max - 1).trimRight()}…';
  }
}

/// Uses the WHATSAPP_NUMBER build setting. Reading it throws if the setting
/// was not provided, so only read this where an order is actually sent.
final whatsAppLinkBuilderProvider = Provider<WhatsAppLinkBuilder>(
  (ref) => WhatsAppLinkBuilder(phone: Env.whatsappNumber),
);
