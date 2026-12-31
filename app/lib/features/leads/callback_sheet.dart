import '../../shared/form_error.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/customer_validation.dart';
import '../../shared/paste_cleanup.dart';
import 'inquiry_models.dart';
import 'inquiry_repository.dart';
import '../../core/text/site_text.dart';
import '../../core/touch_text_menu.dart';

/// Opens the Quick Callback bottom sheet (LED-04), or with [visitor] the form
/// that invites visitors to leave their details.
Future<void> showCallbackSheet(BuildContext context, {bool visitor = false}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => CallbackSheet(visitor: visitor),
  );
}

/// Short form: name, WhatsApp number, service, time slot. Saved with source=callback.
/// The [visitor] version asks for a message instead of a time slot and is saved
/// with source=visitor.
class CallbackSheet extends ConsumerStatefulWidget {
  const CallbackSheet({super.key, this.visitor = false});

  final bool visitor;

  @override
  ConsumerState<CallbackSheet> createState() => _CallbackSheetState();
}

class _CallbackSheetState extends ConsumerState<CallbackSheet> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _message = TextEditingController();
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
    _message.dispose();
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
              message: _message.text,
              source: widget.visitor
                  ? InquirySource.visitor
                  : InquirySource.callback,
              honeypot: _honeypot.text,
            ),
          );
      if (mounted) setState(() => _sent = true);
    } on TooManyRequestsException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = tx('form.failed'));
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
        widget.visitor ? tx('visitor.thanks') : tx('callback.thanks'),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 16),
      FilledButton(
        onPressed: () => Navigator.of(context).maybePop(),
        child: Text(tx('callback.close')),
      ),
    ],
  );

  Widget _form(BuildContext context) {
    final intro = txOrNull('visitor.intro');
    final privacy = txOrNull('visitor.privacy');
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.visitor ? tx('visitor.title') : tx('callback.title'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (widget.visitor && intro != null) ...[
            const SizedBox(height: 8),
            Text(intro),
          ],
          const SizedBox(height: 16),
          TextFormField(
            contextMenuBuilder: touchTextMenu,
            controller: _name,
            decoration: InputDecoration(labelText: tx('callback.name')),
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.name],
            validator: validateCustomerName,
          ),
          const SizedBox(height: 12),
          TextFormField(
            contextMenuBuilder: touchTextMenu,
            controller: _phone,
            decoration: InputDecoration(labelText: tx('callback.phone')),
            keyboardType: TextInputType.phone,
            inputFormatters: phoneInput,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.telephoneNumber],
            validator: validateCustomerPhone,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<ServiceCategory>(
            isExpanded: true,
            initialValue: _service,
            decoration: InputDecoration(labelText: tx('callback.service')),
            items: [
              for (final s in ServiceCategory.values)
                DropdownMenuItem(value: s, child: Text(s.label)),
            ],
            onChanged: (v) => setState(() => _service = v ?? _service),
          ),
          const SizedBox(height: 12),
          if (widget.visitor)
            TextFormField(
              contextMenuBuilder: touchTextMenu,
              controller: _message,
              decoration: InputDecoration(labelText: tx('contact.message')),
              minLines: 1,
              maxLines: 4,
              validator: (v) => (v ?? '').trim().length > maxInquiryMessage
                  ? tx('form.long_message', {'max': maxInquiryMessage})
                  : null,
            )
          else
            DropdownButtonFormField<PreferredSlot?>(
              isExpanded: true,
              initialValue: _slot,
              decoration: InputDecoration(labelText: tx('callback.time')),
              items: [
                DropdownMenuItem<PreferredSlot?>(
                  value: null,
                  child: Text(tx('callback.any_time')),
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
                contextMenuBuilder: touchTextMenu,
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
                : Text(
                    widget.visitor
                        ? tx('visitor.submit')
                        : tx('callback.submit'),
                  ),
          ),
          if (widget.visitor) ...[
            TextButton(
              key: const Key('visitor-skip'),
              onPressed: () => Navigator.of(context).maybePop(),
              child: Text(tx('visitor.skip')),
            ),
            if (privacy != null)
              Text(
                privacy,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ],
      ),
    );
  }
}
