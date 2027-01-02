import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/text/site_text.dart';
import '../../core/touch_text_menu.dart';
import '../../shared/customer_validation.dart';
import '../../shared/form_error.dart';
import '../../shared/paste_cleanup.dart';
import '../leads/inquiry_models.dart';
import '../leads/inquiry_repository.dart';
import 'campaign.dart';
import 'campaign_providers.dart';

/// Name, number and what the visitor wants: one of the campaign's options, or
/// on a booking page a day and time. Saved as a lead with source=campaign.
class CampaignForm extends ConsumerStatefulWidget {
  const CampaignForm({
    super.key,
    required this.campaign,
    this.option,
    this.onOption,
  });

  final Campaign campaign;

  /// Position of the chosen option; null means "not sure yet".
  final int? option;
  final ValueChanged<int?>? onOption;

  @override
  ConsumerState<CampaignForm> createState() => _CampaignFormState();
}

class _CampaignFormState extends ConsumerState<CampaignForm> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _honeypot = TextEditingController();
  DateTime? _day;
  PreferredSlot _slot = PreferredSlot.morning;
  bool _sending = false;
  bool _sent = false;
  String? _error;

  Campaign get _c => widget.campaign;
  bool get _booking => _c.design == CampaignDesign.booking;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _honeypot.dispose();
    _decoyFocus.dispose();
    super.dispose();
  }

  /// What the admin reads in the lead.
  String get _wish {
    final day = _day;
    if (_booking) {
      return day == null ? '' : DateFormat('EEEE d MMMM y').format(day);
    }
    final i = widget.option;
    return i == null || i >= _c.options.length ? '' : _c.options[i].name;
  }

  Future<void> _submit() async {
    final ok = _formKey.currentState!.validate();
    final open = _c.openDaysAt(ref.read(campaignClockProvider)());
    if (_booking && open.isNotEmpty && !open.contains(_day)) {
      setState(() => _error = tx('campaign.no_day'));
      return;
    }
    if (!ok) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    final wish = _wish;
    try {
      await ref
          .read(inquiryRepositoryProvider)
          .submit(
            InquiryRequest(
              name: _name.text,
              phone: _phone.text,
              serviceCategory: _c.service,
              preferredSlot: _booking && _day != null ? _slot : null,
              message: wish.isEmpty ? _c.name : '${_c.name}: $wish',
              source: InquirySource.campaign,
              campaignId: _c.id,
              honeypot: _honeypot.text,
            ),
          );
      if (mounted) setState(() => _sent = true);
    } on TooManyRequestsException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = tx('form.failed'));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  List<Widget> _dayPicker(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final open = _c.openDaysAt(ref.watch(campaignClockProvider)());
    if (open.isEmpty) {
      return [Text(tx('campaign.no_days')), const SizedBox(height: 16)];
    }
    final weekday = DateFormat('EEE');
    final date = DateFormat('d MMM');
    final spoken = DateFormat('EEEE d MMMM');

    Widget cell(DateTime d) {
      final free = open.contains(d);
      final on = d == _day;
      final color = on ? scheme.onPrimary : scheme.onSurface;
      return Semantics(
        button: true,
        enabled: free,
        selected: on,
        label: free
            ? spoken.format(d)
            : tx('campaign.day_taken', {'day': spoken.format(d)}),
        excludeSemantics: true,
        onTap: free ? () => setState(() => _day = d) : null,
        child: Opacity(
          opacity: free ? 1 : 0.4,
          child: Material(
            color: on ? scheme.primary : Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(
                color: on ? scheme.primary : scheme.outlineVariant,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: Key('day-${DateFormat('yyyy-MM-dd').format(d)}'),
              onTap: free
                  ? () => setState(() {
                      _day = d;
                      _error = null;
                    })
                  : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      weekday.format(d),
                      style: t.bodySmall?.copyWith(color: color),
                    ),
                    Text(
                      date.format(d),
                      maxLines: 1,
                      style: t.labelLarge?.copyWith(
                        color: color,
                        decoration: free ? null : TextDecoration.lineThrough,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return [
      Text(tx('campaign.pick_day'), style: t.titleMedium),
      const SizedBox(height: 10),
      LayoutBuilder(
        builder: (context, box) {
          const gap = 6.0;
          // Six a row (a week without Sunday); fewer with enlarged text.
          final least = MediaQuery.textScalerOf(context).scale(46);
          final columns = ((box.maxWidth + gap) / (least + gap)).floor().clamp(
            2,
            6,
          );
          // Rounded down, so the last one always fits its row.
          final width = ((box.maxWidth - gap * (columns - 1)) / columns)
              .floorToDouble();
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final d in _c.visitDays)
                SizedBox(width: width, child: cell(d)),
            ],
          );
        },
      ),
      const SizedBox(height: 20),
      Text(tx('campaign.pick_time'), style: t.titleMedium),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final s in PreferredSlot.values)
            ChoiceChip(
              label: Text(s.label),
              selected: _slot == s,
              onSelected: (_) => setState(() => _slot = s),
            ),
        ],
      ),
      const SizedBox(height: 20),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    if (_sent) {
      return Semantics(
        liveRegion: true,
        child: Column(
          key: const Key('campaign-sent'),
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle_outline, size: 48),
            const SizedBox(height: 12),
            Text(
              tx('campaign.sent'),
              textAlign: TextAlign.center,
              style: t.titleMedium,
            ),
          ],
        ),
      );
    }
    final privacy = txOrNull('visitor.privacy');
    final day = _day;
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_booking) ..._dayPicker(context),
          TextFormField(
            key: const Key('campaign-name'),
            contextMenuBuilder: touchTextMenu,
            controller: _name,
            decoration: InputDecoration(labelText: tx('callback.name')),
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.name],
            validator: validateCustomerName,
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('campaign-phone'),
            contextMenuBuilder: touchTextMenu,
            controller: _phone,
            decoration: InputDecoration(labelText: tx('callback.phone')),
            keyboardType: TextInputType.phone,
            inputFormatters: phoneInput,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.telephoneNumber],
            validator: validateCustomerPhone,
          ),
          if (!_booking && _c.options.isNotEmpty) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<int?>(
              // A new field when a card above is tapped, so it shows that one.
              key: ValueKey('campaign-choice-${widget.option}'),
              isExpanded: true,
              initialValue: widget.option,
              decoration: InputDecoration(
                labelText: tx('campaign.form_option'),
              ),
              items: [
                DropdownMenuItem<int?>(
                  value: null,
                  child: Text(tx('campaign.not_sure')),
                ),
                for (var i = 0; i < _c.options.length; i++)
                  DropdownMenuItem<int?>(
                    value: i,
                    child: Text(_c.options[i].name),
                  ),
              ],
              onChanged: widget.onOption,
            ),
          ],
          // Decoy field: invisible to people, bots fill it.
          ExcludeSemantics(
            child: Offstage(
              child: TextFormField(
                contextMenuBuilder: touchTextMenu,
                key: const Key('campaign-honeypot'),
                controller: _honeypot,
                focusNode: _decoyFocus,
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            FormErrorText(_error!),
          ],
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('campaign-submit'),
            onPressed: _sending ? null : _submit,
            child: _sending
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    _booking && day != null
                        ? tx('campaign.book_day', {
                            'day': DateFormat('EEEE d MMMM').format(day),
                          })
                        : _c.button,
                  ),
          ),
          if (privacy != null) ...[
            const SizedBox(height: 12),
            Text(privacy, textAlign: TextAlign.center, style: t.bodySmall),
          ],
        ],
      ),
    );
  }

  final _decoyFocus = FocusNode(skipTraversal: true, canRequestFocus: false);
}
