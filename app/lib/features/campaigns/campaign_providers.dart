import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cms/cms_repository.dart';
import '../leads/visitor_memory.dart' show VisitorMemory;
import '../leads/visitor_storage_stub.dart'
    if (dart.library.js_interop) '../leads/visitor_storage_web.dart'
    as storage;
import 'campaign.dart';

/// The time now. Replaced in tests.
final campaignClockProvider = Provider<DateTime Function()>(
  (_) => DateTime.now,
);

/// Every campaign this person may read: running ones for visitors, all of
/// them for the signed-in admin. Empty when they cannot be loaded.
final campaignsProvider = FutureProvider<List<Campaign>>(
  (ref) => ref.watch(cmsRepositoryProvider).campaigns(),
);

/// Campaigns running now, in the admin's order.
final liveCampaignsProvider = Provider<List<Campaign>>((ref) {
  final now = ref.watch(campaignClockProvider)();
  return [
    for (final c in ref.watch(campaignsProvider).value ?? const <Campaign>[])
      if (c.isLiveAt(now)) c,
  ];
});

/// Where a visitor can put a campaign away.
enum CampaignSpot { tag, popup, strip }

/// What the visitor has put away, remembered in this browser only (like
/// [VisitorMemory]). Kept per campaign, so a new one shows again.
class CampaignMemory extends Notifier<Set<String>> {
  CampaignMemory({String? Function()? read, void Function(String)? write})
    : _read = read ?? (() => storage.read(_key)),
      _write = write ?? ((v) => storage.write(v, _key));

  static const _key = 'sf-campaigns-closed';
  final String? Function() _read;
  final void Function(String) _write;

  static String _entry(Campaign c, CampaignSpot s) => '${s.name}:${c.id}';

  @override
  Set<String> build() =>
      (_read() ?? '').split(' ').where((e) => e.isNotEmpty).toSet();

  void close(Campaign c, CampaignSpot s) {
    // Only the latest few, so the list cannot grow forever.
    final all = [...state, _entry(c, s)];
    state = all.skip(all.length > 30 ? all.length - 30 : 0).toSet();
    _write(state.join(' '));
  }
}

final campaignMemoryProvider = NotifierProvider<CampaignMemory, Set<String>>(
  CampaignMemory.new,
);

Campaign? _first(Ref ref, CampaignSpot spot, bool Function(Campaign) shows) {
  final closed = ref.watch(campaignMemoryProvider);
  for (final c in ref.watch(liveCampaignsProvider)) {
    // Closing the first one does not bring up the next: that would nag.
    if (shows(c)) {
      return closed.contains(CampaignMemory._entry(c, spot)) ? null : c;
    }
  }
  return null;
}

/// The campaign on the hanging tag, or null.
final tagCampaignProvider = Provider<Campaign?>(
  (ref) => _first(ref, CampaignSpot.tag, (c) => c.showTag),
);
final popupCampaignProvider = Provider<Campaign?>(
  (ref) => _first(ref, CampaignSpot.popup, (c) => c.showPopup),
);
final stripCampaignProvider = Provider<Campaign?>(
  (ref) => _first(ref, CampaignSpot.strip, (c) => c.showStrip),
);
final bandCampaignProvider = Provider<Campaign?>(
  (ref) =>
      ref.watch(liveCampaignsProvider).where((c) => c.showBand).firstOrNull,
);
