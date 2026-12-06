import '../../../shared/form_error.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../cart_notifier.dart';
import '../customer_validation.dart';
import '../order_repository.dart';
import '../url_opener.dart';
import '../whatsapp_link_builder.dart';

/// Name and phone fields plus the "Send on WhatsApp" button.
///
/// Pressing the button:
///  1. checks the fields,
///  2. starts saving the order as a lead (`client_inquiries`, source `order`),
///  3. opens WhatsApp with the order typed in.
///
/// WhatsApp is opened straight away, without waiting for the save: browsers
/// block new tabs that are opened after a network wait. The save is best
/// effort. If it fails (offline, rate limit) the customer can still order.
class SendOnWhatsApp extends ConsumerStatefulWidget {
  const SendOnWhatsApp({super.key});

  @override
  ConsumerState<SendOnWhatsApp> createState() => _SendOnWhatsAppState();
}

class _SendOnWhatsAppState extends ConsumerState<SendOnWhatsApp> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  bool _busy = false; // shows the spinner while WhatsApp is being opened
  bool _inFlight = false; // blocks a second send until the save has finished
  String? _error;
  bool _opened = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_inFlight) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final cart = ref.read(cartProvider);
    if (cart.isEmpty) return;

    final WhatsAppMessage message;
    try {
      message = ref
          .read(whatsAppLinkBuilderProvider)
          .compose(cart, customerName: _name.text);
    } catch (_) {
      setState(
        () => _error = 'Ordering on WhatsApp is not set up yet. Please contact us another way.',
      );
      return;
    }

    _inFlight = true;
    setState(() {
      _busy = true;
      _error = null;
      _opened = false;
    });

    // 1. Start saving the lead (not awaited yet).
    final saved = ref
        .read(orderRepositoryProvider)
        .submit(
          name: _name.text.trim(),
          phone: _phone.text.trim(),
          message: message.fullText,
        )
        .catchError(logOrderSaveFailure);

    // 2. Open WhatsApp right away, still inside the button press.
    bool ok;
    try {
      ok = await ref.read(urlOpenerProvider)(Uri.parse(message.url));
    } catch (_) {
      ok = false;
    }

    if (mounted) {
      setState(() {
        _busy = false;
        _opened = ok;
        _error = ok ? null : 'We could not open WhatsApp. Please check it is installed or try again.';
      });
    }
    await saved; // a second send is blocked until the save has finished
    _inFlight = false;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Send your order', style: textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Enter your details and we will continue the order with you on WhatsApp.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _name,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.name],
            maxLength: 100,
            decoration: const InputDecoration(
              labelText: 'Your name',
              border: OutlineInputBorder(),
              counterText: '',
            ),
            validator: validateCustomerName,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.telephoneNumber],
            maxLength: 16,
            decoration: const InputDecoration(
              labelText: 'Phone number',
              border: OutlineInputBorder(),
              counterText: '',
            ),
            validator: validateCustomerPhone,
            onFieldSubmitted: (_) => _send(),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _busy ? null : _send,
              icon: _busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.chat),
              label: const Text('Send on WhatsApp'),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: FormErrorText(_error!),
            ),
          if (_opened)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'WhatsApp is open with your order. Press send there to place it. '
                'Your cart stays here until you clear it.',
                style: textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}
