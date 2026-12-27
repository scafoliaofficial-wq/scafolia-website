import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/format.dart';
import '../../../shared/state_views.dart';
import '../../../shared/url_opener.dart';
import '../leads/lead_outreach.dart' show whatsAppDigits;
import 'pdf_sharer.dart';
import 'quotation_models.dart';
import 'quotations_repository.dart';

/// The message sent along with the PDF.
String quotationMessage(Quotation q) =>
    'Hello ${q.clientName.trim()}, thank you for your interest in ScaFolia. '
    'Here is quotation ${quoteNumber(q.number ?? 0)}'
    '${q.subject.trim().isEmpty ? '' : ' (${q.subject.trim()})'}, '
    'total ${formatInr(q.totals.total)}. '
    'Please let us know if you have any questions.';

/// `/admin/quotations/:id`: a saved quotation, ready to send.
class QuotationDetailPage extends ConsumerWidget {
  const QuotationDetailPage({super.key, required this.id});
  final String id;

  void _say(ScaffoldMessengerState messenger, String text) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(text), duration: const Duration(seconds: 8)),
    );

  Future<void> _setStatus(
    WidgetRef ref,
    ScaffoldMessengerState messenger,
    QuotationStatus status,
  ) async {
    try {
      await ref.read(quotationsRepositoryProvider).setStatus(id, status);
    } on QuotationException catch (e) {
      _say(messenger, e.message);
    }
    ref
      ..invalidate(quotationProvider(id))
      ..invalidate(quotationsProvider);
  }

  Future<void> _send(
    BuildContext context,
    WidgetRef ref,
    Quotation q,
    Uint8List pdf,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final sharer = ref.read(pdfSharerProvider);
    final text = quotationMessage(q);

    // Nothing may be awaited before this: browsers only allow it from a tap.
    if (sharer.canShare(pdf, q.fileName)) {
      final result = await sharer.share(pdf, q.fileName, text);
      if (result == ShareResult.cancelled) return;
      if (result == ShareResult.failed) {
        _say(messenger, 'Could not open the share menu. Use Download instead.');
        return;
      }
    } else {
      sharer.download(pdf, q.fileName);
      final digits = whatsAppDigits(q.clientPhone);
      final opened =
          digits != null &&
          await ref.read(urlOpenerProvider)(
            Uri.parse(
              'https://wa.me/$digits?text=${Uri.encodeComponent(text)}',
            ),
          );
      if (!opened) {
        _say(
          messenger,
          'The PDF was downloaded, but WhatsApp could not be opened for '
          '${q.clientPhone}. Send the file yourself.',
        );
        return;
      }
      _say(
        messenger,
        'The PDF was downloaded. Attach ${q.fileName} in the WhatsApp chat.',
      );
    }
    if (q.status == QuotationStatus.draft && context.mounted) {
      await _setStatus(ref, messenger, QuotationStatus.sent);
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, Quotation q) async {
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete quotation ${quoteNumber(q.number!)}?'),
        content: const Text('This cannot be undone. The saved client is kept.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('confirm-delete'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await ref.read(quotationsRepositoryProvider).delete(id);
      ref.invalidate(quotationsProvider);
      router.go('/admin/quotations');
    } on QuotationException catch (e) {
      _say(messenger, e.message);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(quotationProvider(id));
    if (data.hasError && !data.hasValue) {
      return ErrorView(
        message: 'Could not load the quotation.',
        onRetry: () => ref.invalidate(quotationProvider(id)),
      );
    }
    if (!data.hasValue) return const LoadingView();
    final q = data.value;
    if (q == null) {
      return const EmptyView(message: 'This quotation no longer exists.');
    }
    final pdf = ref.watch(quotationPdfProvider(id));
    final bytes = pdf.isLoading ? null : pdf.value;
    final sharer = ref.watch(pdfSharerProvider);
    final theme = Theme.of(context);
    final totals = q.totals;

    Widget row(String label, String value, {TextStyle? style}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: style)),
          const SizedBox(width: 12),
          Text(value, style: style),
        ],
      ),
    );
    List<Widget> texts(String title, String body) => [
      if (body.isNotEmpty) ...[
        const SizedBox(height: 16),
        Text(title, style: theme.textTheme.titleSmall),
        const SizedBox(height: 4),
        Text(body),
      ],
    ];

    return Material(
      type: MaterialType.transparency,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Back to quotations',
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () => context.go('/admin/quotations'),
                    ),
                    Expanded(
                      child: Text(
                        'Quotation ${quoteNumber(q.number!)}',
                        style: theme.textTheme.headlineSmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      key: const Key('quote-send'),
                      icon: const Icon(Icons.send),
                      label: Text(
                        bytes == null && !pdf.hasError
                            ? 'Preparing PDF…'
                            : 'Send to client',
                      ),
                      onPressed: bytes == null
                          ? null
                          : () => _send(context, ref, q, bytes),
                    ),
                    OutlinedButton.icon(
                      key: const Key('quote-view'),
                      icon: const Icon(Icons.picture_as_pdf_outlined),
                      label: const Text('View PDF'),
                      onPressed: bytes == null
                          ? null
                          : () => sharer.view(bytes),
                    ),
                    OutlinedButton.icon(
                      key: const Key('quote-download'),
                      icon: const Icon(Icons.download),
                      label: const Text('Download'),
                      onPressed: bytes == null
                          ? null
                          : () => sharer.download(bytes, q.fileName),
                    ),
                    OutlinedButton.icon(
                      key: const Key('quote-edit'),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit'),
                      onPressed: () => context.go('/admin/quotations/$id/edit'),
                    ),
                    OutlinedButton.icon(
                      key: const Key('quote-copy'),
                      icon: const Icon(Icons.copy),
                      label: const Text('Copy to new'),
                      onPressed: () =>
                          context.go('/admin/quotations/new?copy=$id'),
                    ),
                    TextButton.icon(
                      key: const Key('quote-delete'),
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Delete'),
                      onPressed: () => _delete(context, ref, q),
                    ),
                  ],
                ),
                if (pdf.hasError)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Could not make the PDF.',
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ),
                      TextButton(
                        onPressed: () => ref
                          ..invalidate(quotationSettingsProvider)
                          ..invalidate(quotationPdfProvider(id)),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text('Status:'),
                    for (final s in QuotationStatus.values)
                      ChoiceChip(
                        key: Key('quote-status-${s.dbValue}'),
                        label: Text(s.label),
                        selected: q.status == s,
                        onSelected: (_) {
                          if (s == q.status) return;
                          _setStatus(ref, ScaffoldMessenger.of(context), s);
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(q.clientName, style: theme.textTheme.titleMedium),
                        Text(
                          [
                            q.clientPhone,
                            if (q.clientEmail.isNotEmpty) q.clientEmail,
                            if (q.clientAddress.isNotEmpty) q.clientAddress,
                          ].join('\n'),
                        ),
                        const SizedBox(height: 12),
                        Text('Date: ${DateFormat('d MMM y').format(q.date)}'),
                        if (q.subject.isNotEmpty) Text('Subject: ${q.subject}'),
                        const Divider(height: 24),
                        for (final l in q.lines)
                          row(
                            '${l.description}\n${formatQty(l.qty)} × '
                            '${formatInr(l.unitPrice)}',
                            formatInr(l.amount),
                          ),
                        const Divider(height: 24),
                        if (totals.discount > 0 || totals.tax > 0)
                          row('Subtotal', formatInr(totals.subtotal)),
                        if (totals.discount > 0)
                          row('Discount', formatInr(-totals.discount)),
                        if (totals.tax > 0)
                          row(
                            'Tax (${formatQty(q.taxRate)}%)',
                            formatInr(totals.tax),
                          ),
                        row(
                          'Total',
                          formatInr(totals.total),
                          style: theme.textTheme.titleLarge,
                        ),
                        ...texts('Special notes', q.notes),
                        ...texts('Terms and conditions', q.terms),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
