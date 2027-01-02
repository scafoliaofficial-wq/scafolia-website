import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/admin_photo.dart';
import '../../../shared/state_views.dart';
import '../../campaigns/campaign.dart';
import '../../campaigns/campaign_providers.dart';
import '../cms/admin_cms_repository.dart';
import '../widgets/admin_list_tile.dart';
import '../widgets/admin_reorder_list.dart';

String campaignStatusLabel(CampaignStatus s) => switch (s) {
  CampaignStatus.draft => 'Draft',
  CampaignStatus.scheduled => 'Scheduled',
  CampaignStatus.live => 'Live',
  CampaignStatus.ended => 'Ended',
};

/// `/admin/campaigns`: every campaign, in the order that decides which one
/// shows when two want the same place.
class CampaignsAdminPage extends ConsumerStatefulWidget {
  const CampaignsAdminPage({super.key});

  @override
  ConsumerState<CampaignsAdminPage> createState() => _CampaignsAdminPageState();
}

class _CampaignsAdminPageState extends ConsumerState<CampaignsAdminPage> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, [String? done]) async {
    if (_busy) return;
    setState(() => _busy = true);
    void toast(String text) =>
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(text)));
    try {
      await action();
      if (done != null && mounted) toast(done);
    } on CmsAdminException catch (e) {
      if (mounted) toast(e.message);
    } finally {
      if (mounted) {
        ref.invalidate(adminCampaignsProvider);
        refreshPublicCampaigns(ref);
        await waitForReload(ref, adminCampaignsProvider);
      }
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(Campaign c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Delete "${c.name}"?'),
        content: const Text(
          'Its page stops working and it disappears from the site. Leads that '
          'came from it stay. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(d).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('delete-confirm'),
            onPressed: () => Navigator.of(d).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(
      () => ref.read(adminCmsRepositoryProvider).deleteCampaign(c.id),
      'Campaign deleted.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(adminCampaignsProvider);
    final leads = ref.watch(campaignLeadCountsProvider).value ?? const {};
    final now = ref.watch(campaignClockProvider)();
    final scheme = Theme.of(context).colorScheme;
    final date = DateFormat('d MMM y');

    Widget tile(Campaign c, Widget handle) {
      final status = c.statusAt(now);
      final count = leads[c.id];
      return Card(
        margin: EdgeInsets.zero,
        child: AdminListTile(
          leading: SizedBox(
            width: 64,
            child: AdminPhoto(path: c.imagePath, label: c.name),
          ),
          title: Wrap(
            spacing: 10,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(c.name),
              Text(
                campaignStatusLabel(status),
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: switch (status) {
                    CampaignStatus.live => scheme.secondary,
                    CampaignStatus.scheduled => scheme.primary,
                    _ => scheme.onSurfaceVariant,
                  },
                ),
              ),
            ],
          ),
          subtitle: Text(
            '${date.format(c.startsOn)} to ${date.format(c.endsOn)}'
            '${count == null ? '' : ' · $count ${count == 1 ? 'lead' : 'leads'}'}',
          ),
          actions: [
            handle,
            IconButton(
              tooltip: 'Edit',
              icon: const Icon(Icons.edit_outlined),
              onPressed: _busy
                  ? null
                  : () => context.go('/admin/campaigns/${c.id}'),
            ),
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline),
              onPressed: _busy ? null : () => _delete(c),
            ),
          ],
        ),
      );
    }

    return Material(
      type: MaterialType.transparency,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Campaigns',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
                FilledButton.icon(
                  key: const Key('add-campaign'),
                  icon: const Icon(Icons.add),
                  label: const Text('New campaign'),
                  onPressed: _busy
                      ? null
                      : () => context.go('/admin/campaigns/new'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'If two live campaigns use the same place, the one higher in '
              'this list shows.',
            ),
            const SizedBox(height: 12),
            Expanded(
              child: list.when(
                loading: () => const LoadingView(),
                error: (_, _) => ErrorView(
                  message: 'Could not load the campaigns.',
                  onRetry: () => ref.invalidate(adminCampaignsProvider),
                ),
                data: (all) => all.isEmpty
                    ? const EmptyView(
                        message: 'No campaigns yet. Create your first one.',
                        icon: Icons.campaign_outlined,
                      )
                    : AdminReorderList(
                        items: all,
                        keyOf: (c) => Key('campaign-${c.id}'),
                        onMove: _busy
                            ? null
                            : (from, to) => _run(
                                () => ref
                                    .read(adminCmsRepositoryProvider)
                                    .moveCampaign(all, from, to),
                              ),
                        itemBuilder: (_, c, handle) => tile(c, handle),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
