import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/responsive.dart';
import '../url_opener.dart';
import '../whatsapp_link_builder.dart';

const whatsAppGreeting = 'Hello! I have a question about ScaFolia.';

/// Pages where the floating button is not shown: the cart already has its own
/// "Send on WhatsApp" form, which the button would sit on top of.
bool showWhatsAppFab(String location) => location != '/cart';

/// Floating "chat on WhatsApp" button. Shows nothing if the WhatsApp number
/// was not configured, rather than showing a button that cannot work.
class WhatsAppFab extends ConsumerWidget {
  const WhatsAppFab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final WhatsAppLinkBuilder builder;
    try {
      builder = ref.watch(whatsAppLinkBuilderProvider);
    } catch (_) {
      return const SizedBox.shrink();
    }

    Future<void> open() async {
      final ok = await ref.read(urlOpenerProvider)(
        Uri.parse(builder.chatUrl(whatsAppGreeting)),
      );
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text('We could not open WhatsApp.')),
          );
      }
    }

    // WhatsApp green with dark content: white on this green is hard to see.
    const green = Color(0xFF25D366);
    const onGreen = Color(0xDD000000);

    if (!context.isDesktop) {
      // A compact round chat bubble, as on most business websites.
      return FloatingActionButton.small(
        heroTag: 'whatsapp-fab',
        tooltip: 'Chat on WhatsApp',
        backgroundColor: green,
        foregroundColor: onGreen,
        onPressed: open,
        child: const Icon(Icons.chat),
      );
    }
    return FloatingActionButton.extended(
      heroTag: 'whatsapp-fab',
      tooltip: 'Chat on WhatsApp',
      backgroundColor: green,
      foregroundColor: onGreen,
      onPressed: open,
      icon: const Icon(Icons.chat),
      label: const Text('Chat with us'),
    );
  }
}
