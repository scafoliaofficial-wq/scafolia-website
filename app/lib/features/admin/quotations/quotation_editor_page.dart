import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/format.dart';
import '../../../shared/customer_validation.dart';
import '../../../shared/state_views.dart';
import '../orders/order_models.dart' show OrderableItem;
import '../orders/orders_repository.dart' show orderableItemsProvider;
import '../../../shared/paste_cleanup.dart';
import 'clients_page.dart' show clientSubtitle;
import 'quotation_line_dialog.dart';
import 'quotation_models.dart';
import 'quotations_repository.dart';
import '../../../core/touch_text_menu.dart';

/// `/admin/quotations/new` and `/admin/quotations/:id/edit`.
///
/// A new one can start from another quotation ([copyId]) or from a saved
/// client ([clientId]).
class QuotationEditorPage extends ConsumerWidget {
  const QuotationEditorPage({super.key, this.id, this.copyId, this.clientId});

  final String? id;
  final String? copyId;
  final String? clientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final source = id ?? copyId;
    final settings = ref.watch(quotationSettingsProvider);
    final existing = source == null
        ? const AsyncData<Quotation?>(null)
        : ref.watch(quotationProvider(source));
    final clients = clientId == null
        ? const AsyncData<List<Client>>([])
        : ref.watch(clientsProvider);

    final parts = [settings, existing, clients];
    if (parts.any((p) => p.hasError && !p.hasValue)) {
      return ErrorView(
        message: 'Could not load the quotation.',
        onRetry: () {
          ref.invalidate(quotationSettingsProvider);
          if (source != null) ref.invalidate(quotationProvider(source));
          if (clientId != null) ref.invalidate(clientsProvider);
        },
      );
    }
    // Wait for fresh data: the form keeps whatever it first starts with.
    if (parts.any((p) => !p.hasValue || p.isLoading)) {
      return const LoadingView();
    }
    if (source != null && existing.value == null) {
      return const EmptyView(message: 'This quotation no longer exists.');
    }

    final now = DateTime.now();
    final Quotation initial;
    if (id != null) {
      initial = existing.value!;
    } else if (copyId != null) {
      initial = existing.value!.copyAsNew(now);
    } else {
      final client = clients.value!.where((c) => c.id == clientId).firstOrNull;
      initial = Quotation(
        date: now,
        clientName: client?.name ?? '',
        clientPhone: client?.phone ?? '',
        clientEmail: client?.email ?? '',
        clientAddress: client?.address ?? '',
        notes: settings.value!.notes,
        terms: settings.value!.terms,
      );
    }
    return _Editor(initial: initial);
  }
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor({required this.initial});
  final Quotation initial;

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: _q.clientName);
  late final _phone = TextEditingController(text: _q.clientPhone);
  late final _email = TextEditingController(text: _q.clientEmail);
  late final _address = TextEditingController(text: _q.clientAddress);
  late final _subject = TextEditingController(text: _q.subject);
  late final _number = TextEditingController(
    text: _q.number == null ? '' : quoteNumber(_q.number!),
  );
  late final _notes = TextEditingController(text: _q.notes);
  late final _terms = TextEditingController(text: _q.terms);
  late final _discount = TextEditingController(
    text: _q.discount == 0 ? '' : formatQty(_q.discount),
  );
  late final _tax = TextEditingController(
    text: _q.taxRate == 0 ? '' : formatQty(_q.taxRate),
  );
  late DateTime _date = _q.date;
  late final List<QuotationLine> _lines = [..._q.lines];
  bool _saving = false;
  String? _error;

  Quotation get _q => widget.initial;

  @override
  void dispose() {
    for (final c in [
      _name,
      _phone,
      _email,
      _address,
      _subject,
      _number,
      _notes,
      _terms,
      _discount,
      _tax,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  double _amount(TextEditingController c) => parseAmount(c.text) ?? 0;

  Quotation get _draft => Quotation(
    id: _q.id,
    number: int.tryParse(_number.text.trim()),
    date: _date,
    clientName: _name.text,
    clientPhone: _phone.text,
    clientEmail: _email.text,
    clientAddress: _address.text,
    subject: _subject.text,
    notes: _notes.text,
    terms: _terms.text,
    discount: _amount(_discount),
    taxRate: _amount(_tax),
    lines: _lines,
  );

  Future<void> _save() async {
    if (_saving) return;
    final formOk = _form.currentState!.validate();
    final totals = _draft.totals;
    final problem = !formOk
        ? 'Some details need fixing. See the messages in red above.'
        : _lines.isEmpty
        ? 'Add at least one item.'
        : totals.discount > totals.subtotal
        ? 'The discount is more than the subtotal.'
        : null;
    setState(() => _error = problem);
    if (problem != null) return;

    setState(() => _saving = true);
    final router = GoRouter.of(context);
    try {
      final id = await ref.read(quotationsRepositoryProvider).save(_draft);
      ref
        ..invalidate(quotationsProvider)
        ..invalidate(clientsProvider)
        ..invalidate(quotationProvider(id));
      router.go('/admin/quotations/$id');
    } on QuotationException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickClient() async {
    final c = await showDialog<Client>(
      context: context,
      builder: (_) => const _ClientPicker(),
    );
    if (c == null) return;
    _name.text = c.name;
    _phone.text = c.phone;
    _email.text = c.email;
    _address.text = c.address;
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _editLine({int? index, List<OrderableItem>? inventory}) async {
    final line = await showDialog<QuotationLine>(
      context: context,
      builder: (_) => QuotationLineDialog(
        inventory: inventory,
        line: index == null ? null : _lines[index],
      ),
    );
    if (line == null || !mounted) return;
    setState(() {
      index == null ? _lines.add(line) : _lines[index] = line;
      _error = null;
    });
  }

  /// Rate and discount share the rule: empty, or an amount up to [max].
  String? _optionalAmount(String? v, double max) {
    if ((v ?? '').trim().isEmpty) return null;
    final n = parseAmount(v);
    if (n == null) return 'Enter a number';
    return n > max ? 'Too large' : null;
  }

  Widget _field(
    String key,
    String label,
    TextEditingController c, {
    int lines = 1,
    int max = 200,
    TextInputType? type,
    String? helper,
    String? Function(String?)? validator,
    bool live = false,
  }) => TextFormField(
    contextMenuBuilder: touchTextMenu,
    key: Key(key),
    controller: c,
    // Clears a message as soon as the field is fixed.
    autovalidateMode: AutovalidateMode.onUserInteraction,
    minLines: lines,
    maxLines: lines == 1 ? 1 : 10,
    maxLength: max,
    keyboardType: type ?? (lines > 1 ? TextInputType.multiline : null),
    inputFormatters: type == TextInputType.phone ? phoneInput : null,
    decoration: InputDecoration(
      labelText: label,
      helperText: helper,
      counterText: '',
      alignLabelWithHint: lines > 1,
    ),
    validator: (v) => validator?.call(v) ?? validatePrintable(v),
    onChanged: live ? (_) => setState(() {}) : null,
  );

  /// Side by side where there is room, stacked on phones.
  Widget _pair(Widget a, Widget b) => LayoutBuilder(
    builder: (context, box) => box.maxWidth < 520
        ? Column(children: [a, const SizedBox(height: 12), b])
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: a),
              const SizedBox(width: 12),
              Expanded(child: b),
            ],
          ),
  );

  Widget _lineTile(int i) {
    final l = _lines[i];
    return ListTile(
      key: ObjectKey(l),
      contentPadding: const EdgeInsets.only(left: 4, right: 4),
      leading: ReorderableDragStartListener(
        index: i,
        child: const Tooltip(
          message: 'Drag to move',
          child: Padding(
            padding: EdgeInsets.all(12),
            child: Icon(Icons.drag_handle),
          ),
        ),
      ),
      title: Text(l.description),
      subtitle: Text(
        '${formatQty(l.qty)} × ${formatInr(l.unitPrice)} = '
        '${formatInr(l.amount)}',
      ),
      onTap: () => _editLine(index: i),
      trailing: IconButton(
        tooltip: 'Remove ${l.description}',
        icon: const Icon(Icons.delete_outline),
        onPressed: () => setState(() => _lines.removeAt(i)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final inventory = ref.watch(orderableItemsProvider);
    final totals = _draft.totals;
    const gap = SizedBox(height: 12);

    Widget title(String text) => Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 8),
      child: Text(text, style: theme.textTheme.titleMedium),
    );
    Widget sum(String label, double v, {bool strong = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Text(
        '$label: ${formatInr(v)}',
        textAlign: TextAlign.right,
        style: strong ? theme.textTheme.titleLarge : null,
      ),
    );

    return Material(
      type: MaterialType.transparency,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Back',
                        icon: const Icon(Icons.arrow_back),
                        onPressed: () => context.go(
                          _q.id == null
                              ? '/admin/quotations'
                              : '/admin/quotations/${_q.id}',
                        ),
                      ),
                      Expanded(
                        child: Text(
                          _q.id == null
                              ? 'New quotation'
                              : 'Edit quotation ${quoteNumber(_q.number!)}',
                          style: theme.textTheme.headlineSmall,
                        ),
                      ),
                    ],
                  ),
                  title('Client'),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      key: const Key('pick-client'),
                      icon: const Icon(Icons.person_search_outlined),
                      label: const Text('Choose a saved client'),
                      onPressed: _pickClient,
                    ),
                  ),
                  gap,
                  _pair(
                    _field(
                      'quote-name',
                      'Client name',
                      _name,
                      max: 100,
                      validator: (v) =>
                          validateCustomerName(v)
                              ?.replaceAll('your name', 'the client name'),
                    ),
                    _field(
                      'quote-phone',
                      'Phone',
                      _phone,
                      type: TextInputType.phone,
                      helper: 'A client is saved under this number',
                      validator: (v) => validateCustomerPhone(v)
                          ?.replaceAll('your phone number', 'the client phone'),
                    ),
                  ),
                  gap,
                  _pair(
                    _field(
                      'quote-address',
                      'Address (optional)',
                      _address,
                      lines: 2,
                      max: 500,
                    ),
                    _field(
                      'quote-email',
                      'Email (optional)',
                      _email,
                      type: TextInputType.emailAddress,
                    ),
                  ),
                  title('Quotation'),
                  _field(
                    'quote-subject',
                    'Subject, e.g. Quotation for Marine Aquarium',
                    _subject,
                  ),
                  gap,
                  _pair(
                    InkWell(
                      key: const Key('quote-date'),
                      onTap: _pickDate,
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Date',
                          suffixIcon: Icon(Icons.calendar_today_outlined),
                        ),
                        child: Text(DateFormat('d MMM y').format(_date)),
                      ),
                    ),
                    _field(
                      'quote-number',
                      'Quote number',
                      _number,
                      max: 6,
                      type: TextInputType.number,
                      helper: 'Leave empty to use the next number',
                      validator: (v) {
                        final t = (v ?? '').trim();
                        if (t.isEmpty) return null;
                        return RegExp(r'^\d{1,6}$').hasMatch(t) &&
                                int.parse(t) > 0
                            ? null
                            : 'Enter a number, such as 7';
                      },
                    ),
                  ),
                  title('Items'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        key: const Key('add-inventory'),
                        icon: const Icon(Icons.inventory_2_outlined),
                        label: Text(
                          inventory.hasError && !inventory.hasValue
                              ? 'Retry loading inventory'
                              : inventory.value?.isEmpty == true
                              ? 'Inventory is empty'
                              : 'Add from inventory',
                        ),
                        onPressed: inventory.hasError && !inventory.hasValue
                            ? () => ref.invalidate(orderableItemsProvider)
                            : inventory.value?.isNotEmpty == true &&
                                  _lines.length < 100
                            ? () => _editLine(inventory: inventory.value)
                            : null,
                      ),
                      OutlinedButton.icon(
                        key: const Key('add-other'),
                        icon: const Icon(Icons.add),
                        label: const Text('Add another item'),
                        onPressed: _lines.length < 100 ? _editLine : null,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_lines.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        'No items yet. Use "Add another item" for anything '
                        'that is not in the inventory, such as service or '
                        'travel charges.',
                      ),
                    )
                  else
                    Card(
                      child: ReorderableListView(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        buildDefaultDragHandles: false,
                        onReorderItem: (from, to) => setState(
                          () => _lines.insert(to, _lines.removeAt(from)),
                        ),
                        children: [
                          for (var i = 0; i < _lines.length; i++) _lineTile(i),
                        ],
                      ),
                    ),
                  gap,
                  _pair(
                    _field(
                      'quote-discount',
                      'Discount in ₹ (optional)',
                      _discount,
                      type: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      validator: (v) => _optionalAmount(v, 9999999),
                      live: true,
                    ),
                    _field(
                      'quote-tax',
                      'Tax % (optional)',
                      _tax,
                      type: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      validator: (v) => _optionalAmount(v, 100),
                      live: true,
                    ),
                  ),
                  gap,
                  if (totals.discount > 0 || totals.tax > 0)
                    sum('Subtotal', totals.subtotal),
                  if (totals.discount > 0) sum('Discount', -totals.discount),
                  if (totals.tax > 0) sum('Tax', totals.tax),
                  KeyedSubtree(
                    key: const Key('quote-total'),
                    child: sum('Total', totals.total, strong: true),
                  ),
                  title('Notes and terms'),
                  _field(
                    'quote-notes',
                    'Special notes and instructions',
                    _notes,
                    lines: 2,
                    max: 2000,
                  ),
                  gap,
                  _field(
                    'quote-terms',
                    'Terms and conditions',
                    _terms,
                    lines: 3,
                    max: 2000,
                  ),
                  const SizedBox(height: 16),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        _error!,
                        key: const Key('quote-error'),
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                  FilledButton(
                    key: const Key('quote-save'),
                    onPressed: _saving ? null : _save,
                    child: Text(_saving ? 'Saving…' : 'Save quotation'),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ClientPicker extends ConsumerStatefulWidget {
  const _ClientPicker();

  @override
  ConsumerState<_ClientPicker> createState() => _ClientPickerState();
}

class _ClientPickerState extends ConsumerState<_ClientPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(clientsProvider);
    return AlertDialog(
      title: const Text('Choose a saved client'),
      content: SizedBox(
        width: 440,
        height: 420,
        child: Column(
          children: [
            TextField(
              contextMenuBuilder: touchTextMenu,
              autofocus: true,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                labelText: 'Search by name, phone or place',
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: data.when(
                loading: () => const LoadingView(),
                error: (_, _) => ErrorView(
                  message: 'Could not load the clients.',
                  onRetry: () => ref.invalidate(clientsProvider),
                ),
                data: (all) {
                  final shown = all.where((c) => c.matches(_query)).toList();
                  if (shown.isEmpty) {
                    return EmptyView(
                      message: all.isEmpty
                          ? 'No saved clients yet. They are saved when you '
                                'save a quotation.'
                          : 'No clients match.',
                    );
                  }
                  return ListView(
                    children: [
                      for (final c in shown)
                        ListTile(
                          title: Text(c.name),
                          subtitle: Text(clientSubtitle(c)),
                          onTap: () => Navigator.of(context).pop(c),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
