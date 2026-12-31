import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'quotation_models.dart';
import 'quotations_repository.dart';
import '../../../core/touch_text_menu.dart';

/// Edits the address and phone printed on every quotation, and the notes and
/// terms a new one starts with.
Future<void> showQuotationSettings(BuildContext context, WidgetRef ref) async {
  final QuotationSettings current;
  try {
    current = await ref.read(quotationSettingsProvider.future);
  } catch (_) {
    ref.invalidate(quotationSettingsProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not load. Please try again.')),
      );
    }
    return;
  }
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (_) => _SettingsDialog(current),
  );
}

class _SettingsDialog extends ConsumerStatefulWidget {
  const _SettingsDialog(this.current);
  final QuotationSettings current;

  @override
  ConsumerState<_SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends ConsumerState<_SettingsDialog> {
  final _form = GlobalKey<FormState>();
  late final _address = TextEditingController(text: widget.current.address);
  late final _phone = TextEditingController(text: widget.current.phone);
  late final _notes = TextEditingController(text: widget.current.notes);
  late final _terms = TextEditingController(text: widget.current.terms);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_address, _phone, _notes, _terms]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(quotationsRepositoryProvider)
          .saveSettings(
            QuotationSettings(
              address: _address.text,
              phone: _phone.text,
              notes: _notes.text,
              terms: _terms.text,
            ),
          );
      ref.invalidate(quotationSettingsProvider);
      if (mounted) Navigator.of(context).pop();
    } on QuotationException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget field(String label, TextEditingController c, int lines, int max) =>
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: TextFormField(
            contextMenuBuilder: touchTextMenu,
            controller: c,
            minLines: lines,
            maxLines: lines == 1 ? 1 : 8,
            maxLength: max,
            decoration: InputDecoration(labelText: label),
            validator: validatePrintable,
          ),
        );
    return AlertDialog(
      title: const Text('Address and terms'),
      content: SizedBox(
        width: 520,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'The address and phone are printed on every quotation. The '
                  'notes and terms fill in each new one, where you can still '
                  'change them.',
                ),
                field('Your address', _address, 3, 500),
                field('Your phone', _phone, 1, 50),
                field('Special notes', _notes, 2, 2000),
                field('Terms and conditions', _terms, 3, 2000),
                if (_error != null)
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save'),
        ),
      ],
    );
  }
}
