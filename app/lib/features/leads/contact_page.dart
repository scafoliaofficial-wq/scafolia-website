import '../../shared/form_error.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/responsive.dart';
import '../cart/customer_validation.dart';
import 'inquiry_models.dart';
import 'inquiry_repository.dart';

/// Full contact / inquiry page (LED-03).
///
/// [initialService] and [initialMessage] let other pages (e.g. AMC "Enquire")
/// prefill the form through `/contact?service=...&message=...`.
class ContactPage extends ConsumerStatefulWidget {
  const ContactPage({super.key, this.initialService, this.initialMessage});

  final String? initialService;
  final String? initialMessage;

  @override
  ConsumerState<ContactPage> createState() => _ContactPageState();
}

class _ContactPageState extends ConsumerState<ContactPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _message = TextEditingController();
  final _honeypot = TextEditingController();
  late ServiceCategory _service;
  bool _sending = false;
  bool _sent = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = ServiceCategory.values.firstWhere(
      (s) => s.dbValue == widget.initialService,
      orElse: () => ServiceCategory.general,
    );
    _message.text = widget.initialMessage ?? '';
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _message, _honeypot]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _validateEmail(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return null;
    if (!t.contains('@') || t.length > maxInquiryEmailLength) {
      return 'Enter a valid email';
    }
    return null;
  }

  String? _validateMessage(String? v) {
    if ((v ?? '').trim().length > maxInquiryMessage) {
      return 'Message is too long (max $maxInquiryMessage characters)';
    }
    return null;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref
          .read(inquiryRepositoryProvider)
          .submit(
            InquiryRequest(
              name: _name.text,
              phone: _phone.text,
              email: _email.text,
              serviceCategory: _service,
              message: _message.text,
              honeypot: _honeypot.text,
            ),
          );
      // Bots get the same success screen on purpose.
      if (mounted) setState(() => _sent = true);
    } on TooManyRequestsException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not send your request. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _reset() {
    for (final c in [_name, _phone, _email, _message]) {
      c.clear();
    }
    setState(() {
      _sent = false;
      _service = ServiceCategory.general;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: SingleChildScrollView(
        child: ResponsiveContainer(
          maxWidth: 640,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: _sent ? _success(context) : _form(context),
          ),
        ),
      ),
    );
  }

  Widget _success(BuildContext context) {
    return Column(
      key: const Key('inquiry-success'),
      children: [
        const Icon(Icons.check_circle_outline, size: 64),
        const SizedBox(height: 16),
        Text('Thank you!', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        const Text(
          'We have received your request and will contact you shortly.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        OutlinedButton(
          onPressed: _reset,
          child: const Text('Send another request'),
        ),
      ],
    );
  }

  Widget _form(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Contact us', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 16),
          TextFormField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Name'),
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.name],
            validator: validateCustomerName,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _phone,
            decoration: const InputDecoration(labelText: 'Phone / WhatsApp'),
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.telephoneNumber],
            validator: validateCustomerPhone,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _email,
            decoration: const InputDecoration(labelText: 'Email (optional)'),
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            validator: _validateEmail,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<ServiceCategory>(
            initialValue: _service,
            decoration: const InputDecoration(labelText: 'Service'),
            items: [
              for (final s in ServiceCategory.values)
                DropdownMenuItem(value: s, child: Text(s.label)),
            ],
            onChanged: (v) => setState(() => _service = v ?? _service),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _message,
            decoration: const InputDecoration(labelText: 'Message (optional)'),
            minLines: 4,
            maxLines: 8,
            validator: _validateMessage,
          ),
          // Decoy field: invisible and unreachable for people, bots fill it.
          ExcludeSemantics(
            child: Offstage(
              child: TextFormField(
                key: const Key('inquiry-honeypot'),
                controller: _honeypot,
                focusNode: FocusNode(
                  skipTraversal: true,
                  canRequestFocus: false,
                ),
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            FormErrorText(_error!),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _sending ? null : _submit,
            child: _sending
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Send request'),
          ),
        ],
      ),
    );
  }
}
