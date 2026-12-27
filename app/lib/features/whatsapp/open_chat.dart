import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/url_opener.dart';
import 'whatsapp_link_builder.dart';
import '../../core/text/site_text.dart';

/// Opens a WhatsApp chat with the shop, with [text] ready to send. Says so if
/// it cannot (no number configured, or the browser blocked it).
Future<void> openWhatsAppChat(
  BuildContext context,
  WidgetRef ref,
  String text,
) async {
  String? url;
  try {
    url = ref.read(whatsAppLinkBuilderProvider).chatUrl(text);
  } catch (_) {
    url = null; // WhatsApp number not configured
  }
  final ok = url != null && await ref.read(urlOpenerProvider)(Uri.parse(url));
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(tx('whatsapp.failed'))));
  }
}
