import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/state_views.dart';
import '../../../shared/url_opener.dart';
import '../orders/lead_order.dart';
import 'lead.dart';
import 'lead_outreach.dart';
import 'leads_repository.dart';
import '../../../core/touch_text_menu.dart';

/// `/admin/leads/:id`: everything about one lead, plus its timeline.
/// Opening an unread lead marks it as read.
class LeadDetailPage extends ConsumerStatefulWidget {
  const LeadDetailPage({super.key, required this.leadId});

  final String leadId;

  @override
  ConsumerState<LeadDetailPage> createState() => _LeadDetailPageState();
}

class _LeadDetailPageState extends ConsumerState<LeadDetailPage> {
  bool _markedRead = false;

  Future<void> _markRead() async {
    _markedRead = true;
    try {
      await ref.read(leadsRepositoryProvider).markRead(widget.leadId);
      // The list shows unread dots, so it must reload.
      ref.invalidate(adminLeadsProvider);
    } catch (_) {
      // Not critical: the lead simply stays unread.
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(leadDetailProvider(widget.leadId), (_, next) {
      final lead = next.value;
      if (lead != null && lead.isUnread && !_markedRead) _markRead();
    });
    final lead = ref.watch(leadDetailProvider(widget.leadId));

    return Material(
      type: MaterialType.transparency,
      child: lead.when(
        loading: () => const LoadingView(),
        error: (_, _) => ErrorView(
          message: 'Could not load this lead.',
          onRetry: () => ref.invalidate(leadDetailProvider(widget.leadId)),
        ),
        data: (l) => l == null
            ? EmptyView(
                message: 'This lead no longer exists.',
                action: FilledButton(
                  onPressed: () => context.go('/admin/leads'),
                  child: const Text('Back to leads'),
                ),
              )
            : _Detail(lead: l),
      ),
    );
  }
}

class _Detail extends ConsumerWidget {
  const _Detail({required this.lead});
  final Lead lead;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final date = DateFormat('d MMM y, h:mm a');
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Back to leads',
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => context.go('/admin/leads'),
                  ),
                  Expanded(
                    child: Text(
                      lead.name,
                      style: theme.textTheme.headlineSmall,
                    ),
                  ),
                  Chip(
                    key: const Key('lead-status'),
                    label: Text(lead.status.label),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Field('Phone', lead.phone, selectable: true),
                      _Field('Email', lead.email),
                      _Field('Service', lead.service),
                      _Field('Preferred time', lead.preferredSlot),
                      _Field('Source', lead.source.label),
                      _Field('Received', date.format(lead.createdAt)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text('Message', style: theme.textTheme.titleMedium),
              const SizedBox(height: 4),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: SelectableText(
                    contextMenuBuilder: touchTextMenu,
                    (lead.message ?? '').trim().isEmpty
                        ? 'No message.'
                        : lead.message!,
                    key: const Key('lead-message'),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _WhatsAppButton(lead: lead),
                  OutlinedButton.icon(
                    key: const Key('lead-create-order'),
                    icon: const Icon(Icons.receipt_long_outlined),
                    label: const Text('Create order'),
                    onPressed: () => context.go(newOrderPathForLead(lead.id)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _StatusActions(lead: lead),
              const SizedBox(height: 20),
              Text('Timeline', style: theme.textTheme.titleMedium),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const Key('add-note'),
                  icon: const Icon(Icons.add),
                  label: const Text('Add note'),
                  onPressed: () => _noteFlow(context, ref, lead.id),
                ),
              ),
              _Timeline(lead: lead, dateFormat: date),
            ],
          ),
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field(this.label, this.value, {this.selectable = false});

  final String label;
  final String? value;
  final bool selectable;

  @override
  Widget build(BuildContext context) {
    final text = (value ?? '').trim().isEmpty ? '-' : value!;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          Expanded(
            child: selectable
                ? SelectableText(contextMenuBuilder: touchTextMenu, text)
                : Text(text),
          ),
        ],
      ),
    );
  }
}

class _Timeline extends ConsumerWidget {
  const _Timeline({required this.lead, required this.dateFormat});

  final Lead lead;
  final DateFormat dateFormat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final events = ref.watch(leadEventsProvider(lead.id));
    return events.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => SizedBox(
        height: 240,
        child: ErrorView(
          message: 'Could not load the timeline.',
          onRetry: () => ref.invalidate(leadEventsProvider(lead.id)),
        ),
      ),
      data: (list) => Card(
        child: Column(
          children: [
            _Entry(
              key: const Key('event-received'),
              icon: Icons.mail_outline,
              title: 'Lead received',
              subtitle: dateFormat.format(lead.createdAt),
            ),
            for (final e in list)
              _Entry(
                key: Key('event-${e.id}'),
                icon: e.isStatusChange ? Icons.swap_horiz : Icons.notes,
                title: e.title,
                subtitle: dateFormat.format(e.createdAt),
                note: e.note,
                onEdit: e.isNote
                    ? () => _noteFlow(context, ref, lead.id, event: e)
                    : null,
              ),
          ],
        ),
      ),
    );
  }
}

class _Entry extends StatelessWidget {
  const _Entry({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.note,
    this.onEdit,
  });

  final VoidCallback? onEdit;

  final IconData icon;
  final String title;
  final String subtitle;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final hasNote = (note ?? '').trim().isNotEmpty;
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Text(subtitle), if (hasNote) Text(note!)],
      ),
      isThreeLine: hasNote,
      trailing: onEdit == null
          ? null
          : IconButton(
              tooltip: 'Edit note',
              icon: const Icon(Icons.edit_outlined),
              onPressed: onEdit,
            ),
    );
  }
}

/// One button per other status; the next step is emphasised.
class _StatusActions extends ConsumerWidget {
  const _StatusActions({required this.lead});
  final Lead lead;

  Future<void> _change(
    BuildContext context,
    WidgetRef ref,
    LeadStatus to,
  ) async {
    final note = await showDialog<String>(
      context: context,
      builder: (_) => ChangeStatusDialog(from: lead.status, to: to),
    );
    if (note == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(leadsRepositoryProvider).changeStatus(lead.id, to, note);
      ref.invalidate(leadDetailProvider(lead.id));
      ref.invalidate(leadEventsProvider(lead.id));
      ref.invalidate(adminLeadsProvider);
      messenger.showSnackBar(SnackBar(content: Text('Marked as ${to.label}.')));
    } on LeadStatusException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final next = lead.status.next;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final s in LeadStatus.values)
          if (s != lead.status)
            s == next
                ? FilledButton(
                    key: Key('status-${s.dbValue}'),
                    onPressed: () => _change(context, ref, s),
                    child: Text('Mark ${s.label}'),
                  )
                : OutlinedButton(
                    key: Key('status-${s.dbValue}'),
                    onPressed: () => _change(context, ref, s),
                    child: Text('Mark ${s.label}'),
                  ),
      ],
    );
  }
}

/// Asks for the required note. Pops the trimmed note, or null on cancel.
class ChangeStatusDialog extends StatefulWidget {
  const ChangeStatusDialog({super.key, required this.from, required this.to});
  final LeadStatus from;
  final LeadStatus to;

  @override
  State<ChangeStatusDialog> createState() => _ChangeStatusDialogState();
}

class _ChangeStatusDialogState extends State<ChangeStatusDialog> {
  final _note = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _submit() {
    final n = _note.text.trim();
    if (n.isEmpty) {
      setState(() => _error = 'A note is required.');
      return;
    }
    Navigator.of(context).pop(n);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('${widget.from.label} → ${widget.to.label}'),
      content: TextField(
        contextMenuBuilder: touchTextMenu,
        key: const Key('status-note'),
        controller: _note,
        autofocus: true,
        maxLines: 3,
        maxLength: maxStatusNote,
        decoration: InputDecoration(labelText: 'Note', errorText: _error),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('status-confirm'),
          onPressed: _submit,
          child: const Text('Confirm'),
        ),
      ],
    );
  }
}

/// Opens WhatsApp to the lead's number with a message suited to their status.
class _WhatsAppButton extends ConsumerWidget {
  const _WhatsAppButton({required this.lead});
  final Lead lead;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = outreachUrl(lead);
    return OutlinedButton.icon(
      key: const Key('lead-whatsapp'),
      icon: const Icon(Icons.chat),
      label: const Text('Message on WhatsApp'),
      onPressed: url == null
          ? null
          : () async {
              final messenger = ScaffoldMessenger.of(context);
              final ok = await ref.read(urlOpenerProvider)(Uri.parse(url));
              if (!ok) {
                messenger.showSnackBar(
                  const SnackBar(content: Text('Could not open WhatsApp.')),
                );
              }
            },
    );
  }
}

/// Adds a note, or edits [event] when given. Reloads the timeline on success.
Future<void> _noteFlow(
  BuildContext context,
  WidgetRef ref,
  String leadId, {
  LeadEvent? event,
}) async {
  final text = await showDialog<String>(
    context: context,
    builder: (_) => NoteDialog(initial: event?.note),
  );
  if (text == null || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  final repo = ref.read(leadsRepositoryProvider);
  try {
    if (event == null) {
      await repo.addNote(leadId, text);
    } else {
      await repo.editNote(event.id, text);
    }
    ref.invalidate(leadEventsProvider(leadId));
  } on LeadStatusException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
  }
}

/// A note editor. Pops the trimmed text, or null on cancel.
class NoteDialog extends StatefulWidget {
  const NoteDialog({super.key, this.initial});
  final String? initial;

  @override
  State<NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<NoteDialog> {
  late final _text = TextEditingController(text: widget.initial ?? '');
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final t = _text.text.trim();
    if (t.isEmpty) {
      setState(() => _error = 'A note cannot be empty.');
      return;
    }
    Navigator.of(context).pop(t);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.initial == null ? 'Add note' : 'Edit note'),
      content: TextField(
        contextMenuBuilder: touchTextMenu,
        key: const Key('note-text'),
        controller: _text,
        autofocus: true,
        maxLines: 4,
        maxLength: maxStatusNote,
        decoration: InputDecoration(labelText: 'Note', errorText: _error),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('note-save'),
          onPressed: _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
