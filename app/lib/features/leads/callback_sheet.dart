import '../../shared/form_error.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/customer_validation.dart';
import 'inquiry_models.dart';
import 'inquiry_repository.dart';

/// Opens the Quick Callback bottom sheet (LED-04).
Future<void> showCallbackSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => const CallbackSheet(),
  );
}

/// Short form: name, WhatsApp number, service, time slot. Saved with source=callback.
class CallbackSheet extends ConsumerStatefulWidget {
  const CallbackSheet({super.key});

  @override
  ConsumerState<CallbackSheet> createState() => _CallbackSheetState();
}

class _CallbackSheetState extends ConsumerState<CallbackSheet> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _honeypot = TextEditingController();
  ServiceCategory _service = ServiceCategory.general;
  PreferredSlot? _slot;
  bool _sending = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _honeypot.dispose();
    super.dispose();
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
              serviceCategory: _service,
              preferredSlot: _slot,
              source: InquirySource.callback,
              honeypot: _honeypot.text,
            ),
          );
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

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + bottomInset),
      child: SingleChildScrollView(
        child: _sent ? _success(context) : _form(context),
      ),
    );
  }

  Widget _success(BuildContext context) => Column(
    key: const Key('callback-success'),
    mainAxisSize: MainAxisSize.min,
    children: [
      const Icon(Icons.check_circle_outline, size: 48),
      const SizedBox(height: 12),
      Text(
        'We will call you back soon',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 16),
      FilledButton(
        onPressed: () => Navigator.of(context).maybePop(),
        child: const Text('Close'),
      ),
    ],
  );

  Widget _form(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Request a callback',
            style: Theme.of(context).textTheme.titleLarge,
          ),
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
            decoration: const InputDecoration(labelText: 'WhatsApp number'),
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.telephoneNumber],
            validator: validateCustomerPhone,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<ServiceCategory>(
            isExpanded: true,
            initialValue: _service,
            decoration: const InputDecoration(labelText: 'Service'),
            items: [
              for (final s in ServiceCategory.values)
                DropdownMenuItem(value: s, child: Text(s.label)),
            ],
            onChanged: (v) => setState(() => _service = v ?? _service),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<PreferredSlot?>(
            isExpanded: true,
            initialValue: _slot,
            decoration: const InputDecoration(
              labelText: 'Preferred time (optional)',
            ),
            items: [
              const DropdownMenuItem<PreferredSlot?>(
                value: null,
                child: Text('Any time'),
              ),
              for (final s in PreferredSlot.values)
                DropdownMenuItem<PreferredSlot?>(
                  value: s,
                  child: Text(s.label),
                ),
            ],
            onChanged: (v) => setState(() => _slot = v),
          ),
          // Decoy field: invisible to people, bots fill it.
          ExcludeSemantics(
            child: Offstage(
              child: TextFormField(
                key: const Key('callback-honeypot'),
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
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _sending ? null : _submit,
            child: _sending
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Request callback'),
          ),
        ],
      ),
    );
  }
}
