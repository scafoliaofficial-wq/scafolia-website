import '../../shared/form_error.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/responsive.dart';
import '../../core/site_info.dart';
import '../../shared/customer_validation.dart';
import '../../shared/paste_cleanup.dart';
import '../../shared/motion.dart';
import '../../shared/url_opener.dart';
import '../site/page_layout.dart';
import '../site/site_footer.dart';
import '../whatsapp/open_chat.dart';
import 'inquiry_models.dart';
import 'inquiry_repository.dart';
import '../../core/text/site_text.dart';
import '../../core/touch_text_menu.dart';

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
      return tx('form.bad_email');
    }
    return null;
  }

  String? _validateMessage(String? v) {
    if ((v ?? '').trim().length > maxInquiryMessage) {
      return tx('form.long_message', {'max': maxInquiryMessage});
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
        setState(() => _error = tx('form.failed'));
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
    final main = _sent ? _success(context) : _form(context);
    return Material(
      type: MaterialType.transparency,
      child: PublicPage(
        header: PageHeader(
          eyebrow: tx('contact.eyebrow'),
          title: tx('contact.title'),
          intro: txOrNull('contact.intro'),
        ),
        child: context.isDesktop
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 7, child: main),
                  const SizedBox(width: 72),
                  const Expanded(flex: 4, child: _ContactDetails()),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  main,
                  const SizedBox(height: 56),
                  const _ContactDetails(),
                ],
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
        Text(
          tx('contact.thanks'),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(tx('contact.thanks_text'), textAlign: TextAlign.center),
        const SizedBox(height: 24),
        OutlinedButton(onPressed: _reset, child: Text(tx('contact.again'))),
      ],
    );
  }

  Widget _form(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            contextMenuBuilder: touchTextMenu,
            controller: _name,
            decoration: InputDecoration(labelText: tx('contact.name')),
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.name],
            validator: validateCustomerName,
          ),
          const SizedBox(height: 16),
          TextFormField(
            contextMenuBuilder: touchTextMenu,
            controller: _phone,
            decoration: InputDecoration(labelText: tx('contact.phone')),
            keyboardType: TextInputType.phone,
            inputFormatters: phoneInput,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.telephoneNumber],
            validator: validateCustomerPhone,
          ),
          const SizedBox(height: 16),
          TextFormField(
            contextMenuBuilder: touchTextMenu,
            controller: _email,
            decoration: InputDecoration(labelText: tx('contact.email')),
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            validator: _validateEmail,
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<ServiceCategory>(
            isExpanded: true,
            initialValue: _service,
            decoration: InputDecoration(labelText: tx('contact.service')),
            items: [
              for (final s in ServiceCategory.values)
                DropdownMenuItem(value: s, child: Text(s.label)),
            ],
            onChanged: (v) => setState(() => _service = v ?? _service),
          ),
          const SizedBox(height: 16),
          TextFormField(
            contextMenuBuilder: touchTextMenu,
            controller: _message,
            decoration: InputDecoration(
              labelText: tx('contact.message'),
              alignLabelWithHint: true,
            ),
            minLines: 4,
            maxLines: 8,
            validator: _validateMessage,
          ),
          // Decoy field: invisible and unreachable for people, bots fill it.
          ExcludeSemantics(
            child: Offstage(
              child: TextFormField(
                contextMenuBuilder: touchTextMenu,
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
                : Text(tx('contact.submit')),
          ),
        ],
      ),
    );
  }
}

/// Other ways to reach the shop, and what follows an enquiry.
class _ContactDetails extends ConsumerWidget {
  const _ContactDetails();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(tx('contact.chat_heading'), style: t.headlineSmall),
        const SizedBox(height: 8),
        ArrowLink(
          label: tx('contact.whatsapp', {'phone': SiteInfo.phoneDisplay}),
          onPressed: () => openWhatsAppChat(context, ref, planGreeting),
        ),
        ArrowLink(
          label: tx('contact.instagram'),
          onPressed: () =>
              ref.read(urlOpenerProvider)(Uri.parse(SiteInfo.instagramUrl)),
        ),
        const SizedBox(height: 32),
        Text(tx('contact.next_heading'), style: t.headlineSmall),
        const SizedBox(height: 16),
        for (var i = 1; i <= 3; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 28,
                  child: Text(
                    '$i',
                    style: t.titleMedium?.copyWith(color: scheme.primary),
                  ),
                ),
                Expanded(
                  child: Text(
                    tx('contact.next$i'),
                    style: t.bodyLarge?.copyWith(height: 1.5),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
