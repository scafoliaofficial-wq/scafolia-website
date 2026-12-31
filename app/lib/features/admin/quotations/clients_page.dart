import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/state_views.dart';
import 'quotation_models.dart';
import 'quotations_repository.dart';
import '../../../core/touch_text_menu.dart';

/// `/admin/quotations/clients`: everyone a quotation was made for.
class ClientsPage extends ConsumerStatefulWidget {
  const ClientsPage({super.key});

  @override
  ConsumerState<ClientsPage> createState() => _ClientsPageState();
}

class _ClientsPageState extends ConsumerState<ClientsPage> {
  String _query = '';

  Future<void> _delete(Client c) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete ${c.name}?'),
        content: const Text(
          'The saved details are removed. Quotations already made for this '
          'client are kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(quotationsRepositoryProvider).deleteClient(c.id);
    } on QuotationException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
    ref.invalidate(clientsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(clientsProvider);
    return Material(
      type: MaterialType.transparency,
      // The whole page scrolls, so the keyboard cannot squeeze out the list.
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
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
                Text(
                  'Clients',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Saved whenever you save a quotation. Tap a client to make a '
                'new quotation for them.',
              ),
            ),
            TextField(
              contextMenuBuilder: touchTextMenu,
              key: const Key('client-search'),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                labelText: 'Search by name, phone or place',
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 8),
            data.when(
              loading: () => const SizedBox(height: 280, child: LoadingView()),
              error: (_, _) => SizedBox(
                height: 280,
                child: ErrorView(
                  message: 'Could not load the clients.',
                  onRetry: () => ref.invalidate(clientsProvider),
                ),
              ),
              data: (all) {
                final shown = all.where((c) => c.matches(_query)).toList();
                if (shown.isEmpty) {
                  return SizedBox(
                    height: 280,
                    child: EmptyView(
                      message: all.isEmpty
                          ? 'No saved clients yet.'
                          : 'No clients match.',
                    ),
                  );
                }
                return ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: shown.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final c = shown[i];
                    return ListTile(
                      title: Text(c.name),
                      subtitle: Text(clientSubtitle(c)),
                      onTap: () =>
                          context.go('/admin/quotations/new?client=${c.id}'),
                      trailing: IconButton(
                        tooltip: 'Delete ${c.name}',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _delete(c),
                      ),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

String clientSubtitle(Client c) => [
  c.phone,
  if (c.address.isNotEmpty) c.address.replaceAll('\n', ', '),
  if (c.email.isNotEmpty) c.email,
].join('  ·  ');
