import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/state_views.dart';
import '../leads/lead.dart';
import '../leads/leads_repository.dart';
import 'create_order_page.dart';
import 'order_models.dart';

/// Where "Create order" on a lead leads.
String newOrderPathForLead(String leadId) =>
    '/admin/orders/new?lead=${Uri.encodeQueryComponent(leadId)}';

/// Starting values for an order created from [lead]: who, how to reach them,
/// and what they asked for as notes. Lines are left for the admin to add.
OrderDraft draftFromLead(Lead lead) {
  String oneLine(String s) => s.replaceAll(RegExp(r'[ \t]+'), ' ').trim();
  final service = oneLine(lead.service);
  final message = (lead.message ?? '').trim();
  var notes = [
    if (service.isNotEmpty) 'Requested: $service',
    if (message.isNotEmpty) message,
  ].join('\n\n');
  if (notes.length > maxOrderNotes) {
    notes = '${notes.substring(0, maxOrderNotes - 1)}…';
  }
  return OrderDraft(
    customerName: oneLine(lead.name),
    phone: lead.phone.trim(),
    notes: notes,
    inquiryId: lead.id,
  );
}

/// `/admin/orders/new`, optionally `?lead=<id>` to start from a lead.
/// Without a lead it is the blank form.
class NewOrderPage extends ConsumerWidget {
  const NewOrderPage({super.key, this.leadId});
  final String? leadId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = leadId;
    if (id == null || id.isEmpty) return const CreateOrderPage();
    final lead = ref.watch(leadDetailProvider(id));
    return lead.when(
      loading: () => const LoadingView(),
      error: (_, _) => ErrorView(
        message: 'Could not load the lead.',
        onRetry: () => ref.invalidate(leadDetailProvider(id)),
      ),
      data: (l) => l == null
          ? EmptyView(
              message: 'This lead no longer exists.',
              action: FilledButton(
                onPressed: () => context.go('/admin/orders/new'),
                child: const Text('Start a blank order'),
              ),
            )
          : CreateOrderPage(
              key: ValueKey('lead-${l.id}'),
              initial: draftFromLead(l),
            ),
    );
  }
}
