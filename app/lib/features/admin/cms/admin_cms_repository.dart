import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase_client.dart';
import '../../campaigns/campaign.dart';
import '../../campaigns/campaign_providers.dart' show campaignsProvider;
import '../../cms/cms_repository.dart'
    show
        amcTiersProvider,
        founderProvider,
        galleryProvider,
        homeHeroProvider,
        homeVideoProvider,
        milestonesProvider,
        portfolioProvider,
        pressProvider,
        transformationsProvider;
import '../../cms/home_hero.dart';
import '../../cms/home_video.dart';
import '../../gallery/gallery_models.dart';
import 'admin_cms_models.dart';

class CmsAdminException implements Exception {
  const CmsAdminException(this.message);
  final String message;
  @override
  String toString() => message;
}

const _network = 'Could not save. Check your connection and try again.';
const _gone =
    'This entry no longer exists or you are not allowed to change it.';

/// Admin writes to the CMS tables. Functions are injected so tests stay offline.
class AdminCmsRepository {
  AdminCmsRepository({
    this.fetchRows,
    this.insertRow,
    this.updateRow,
    this.deleteRow,
    this.fetchFounder,
    this.upsertFounder,
    this.fetchHomeVideo,
    this.upsertHomeVideo,
    this.fetchHomeHero,
    this.upsertHomeHero,
    this.countCampaignLeads,
  });

  /// Rows of [table] ordered by `sort_order`.
  final Future<List<Map<String, dynamic>>> Function(String table)? fetchRows;
  final Future<void> Function(String table, Map<String, dynamic> row)?
  insertRow;

  /// Return how many rows changed (0 when gone or not allowed).
  final Future<int> Function(String table, String id, Map<String, dynamic> row)?
  updateRow;
  final Future<int> Function(String table, String id)? deleteRow;
  final Future<Map<String, dynamic>?> Function()? fetchFounder;
  final Future<void> Function(Map<String, dynamic> row)? upsertFounder;
  final Future<Map<String, dynamic>?> Function()? fetchHomeVideo;
  final Future<void> Function(Map<String, dynamic> row)? upsertHomeVideo;
  final Future<Map<String, dynamic>?> Function()? fetchHomeHero;
  final Future<void> Function(Map<String, dynamic> row)? upsertHomeHero;
  final Future<int> Function(String campaignId)? countCampaignLeads;

  Future<T> _guard<T>(Future<T> Function() f) async {
    try {
      return await f();
    } catch (_) {
      throw const CmsAdminException(_network);
    }
  }

  Future<void> _insert(String table, Map<String, dynamic> row) =>
      _guard(() => insertRow!(table, row));

  Future<void> _update(
    String table,
    String id,
    Map<String, dynamic> row,
  ) async {
    if (await _guard(() => updateRow!(table, id, row)) == 0) {
      throw const CmsAdminException(_gone);
    }
  }

  Future<void> _delete(String table, String id) async {
    if (await _guard(() => deleteRow!(table, id)) == 0) {
      throw const CmsAdminException(_gone);
    }
  }

  /// Moves [rows][from] to place [to], then gives every row the sort position
  /// equal to its place in the list (only rows whose position changed are
  /// written). This also repairs equal positions.
  Future<void> _move<T>(
    String table,
    List<T> rows,
    int from,
    int to,
    String Function(T) id,
    int Function(T) order,
  ) async {
    if (from == to || from < 0 || to < 0) return;
    if (from >= rows.length || to >= rows.length) return;
    final list = [...rows];
    list.insert(to, list.removeAt(from));
    final changed = [
      for (var k = 0; k < list.length; k++)
        if (order(list[k]) != k) (id: id(list[k]), place: k),
    ];
    // A few at a time: a long move changes every row in between.
    for (var start = 0; start < changed.length; start += 10) {
      await Future.wait([
        for (final row in changed.skip(start).take(10))
          _update(table, row.id, {'sort_order': row.place}),
      ]);
    }
  }

  // ---- founder ----
  Future<FounderDraft> founder() async {
    final row = await fetchFounder!();
    return row == null ? const FounderDraft() : FounderDraft.fromJson(row);
  }

  Future<void> saveFounder(FounderDraft d) async {
    final err =
        validateFounderName(d.name) ??
        validateMaxLength(d.headline, 150) ??
        validateMaxLength(d.bio, 4000) ??
        validateMaxLength(d.credentials, 500);
    if (err != null) throw CmsAdminException(err);
    await _guard(() => upsertFounder!(d.toRow()));
  }

  // ---- home page video ----
  Future<HomeVideo> homeVideo() async =>
      HomeVideo.fromRow(await fetchHomeVideo!());

  Future<void> saveHomeVideo(HomeVideo v) async {
    final err = validateMaxLength(v.caption, maxHomeVideoCaption);
    if (err != null) throw CmsAdminException(err);
    await _guard(() => upsertHomeVideo!(v.toRow()));
  }

  // ---- top of the home page ----
  Future<HomeHero> homeHero() async => HomeHero.fromRow(await fetchHomeHero!());

  Future<void> saveHomeHero(HomeHero h) =>
      _guard(() => upsertHomeHero!(h.toRow()));

  // ---- milestones ----
  Future<List<AdminMilestone>> milestones() async =>
      (await _guard(() => fetchRows!('milestones')))
          .map(AdminMilestone.fromJson)
          .toList();

  Map<String, dynamic> _milestoneRow(String label, int value, String suffix) =>
      {'label': label.trim(), 'value': value, 'suffix': suffix.trim()};

  Future<void> addMilestone(
    String label,
    int value,
    String suffix, {
    required int sortOrder,
  }) async {
    final err =
        validateMilestoneLabel(label) ??
        validateMilestoneValue('$value') ??
        validateMilestoneSuffix(suffix);
    if (err != null) throw CmsAdminException(err);
    await _insert('milestones', {
      ..._milestoneRow(label, value, suffix),
      'sort_order': sortOrder,
    });
  }

  Future<void> updateMilestone(
    String id,
    String label,
    int value,
    String suffix,
  ) async {
    final err =
        validateMilestoneLabel(label) ??
        validateMilestoneValue('$value') ??
        validateMilestoneSuffix(suffix);
    if (err != null) throw CmsAdminException(err);
    await _update('milestones', id, _milestoneRow(label, value, suffix));
  }

  Future<void> deleteMilestone(String id) => _delete('milestones', id);

  Future<void> moveMilestone(List<AdminMilestone> all, int from, int to) =>
      _move('milestones', all, from, to, (m) => m.id, (m) => m.sortOrder);

  // ---- press ----
  Future<List<AdminPress>> press() async =>
      (await _guard(() => fetchRows!('press_highlights')))
          .map(AdminPress.fromJson)
          .toList();

  Map<String, dynamic> _pressRow(
    String title,
    String source,
    String url,
    String date,
  ) {
    final err =
        validatePressTitle(title) ??
        validateMaxLength(source, 100) ??
        validatePressUrl(url) ??
        validatePressDate(date);
    if (err != null) throw CmsAdminException(err);
    String? opt(String v) => v.trim().isEmpty ? null : v.trim();
    return {
      'title': title.trim(),
      'source': opt(source),
      'url': opt(url),
      'published_on': opt(date),
    };
  }

  Future<void> addPress(
    String title,
    String source,
    String url,
    String date, {
    required int sortOrder,
  }) => _insert('press_highlights', {
    ..._pressRow(title, source, url, date),
    'sort_order': sortOrder,
  });

  Future<void> updatePress(
    String id,
    String title,
    String source,
    String url,
    String date,
  ) => _update('press_highlights', id, _pressRow(title, source, url, date));

  Future<void> deletePress(String id) => _delete('press_highlights', id);

  Future<void> movePress(List<AdminPress> all, int from, int to) =>
      _move('press_highlights', all, from, to, (p) => p.id, (p) => p.sortOrder);

  // ---- portfolio ----
  Future<List<AdminProject>> projects() async =>
      (await _guard(() => fetchRows!('portfolio_projects')))
          .map(AdminProject.fromJson)
          .toList();

  Map<String, dynamic> _projectRow(ProjectDraft d) {
    final err = d.validate();
    if (err != null) throw CmsAdminException(err);
    return d.toRow();
  }

  Future<void> addProject(ProjectDraft d, {required int sortOrder}) => _insert(
    'portfolio_projects',
    {..._projectRow(d), 'sort_order': sortOrder},
  );

  Future<void> updateProject(String id, ProjectDraft d) =>
      _update('portfolio_projects', id, _projectRow(d));

  Future<void> deleteProject(String id) => _delete('portfolio_projects', id);

  Future<void> moveProject(List<AdminProject> all, int from, int to) => _move(
    'portfolio_projects',
    all,
    from,
    to,
    (p) => p.id,
    (p) => p.sortOrder,
  );

  // ---- transformations ----
  Future<List<AdminTransformation>> transformations() async =>
      (await _guard(() => fetchRows!('transformations')))
          .map(AdminTransformation.fromJson)
          .toList();

  Map<String, dynamic> _transformationRow(TransformationDraft d) {
    final err = d.validate();
    if (err != null) throw CmsAdminException(err);
    return d.toRow();
  }

  Future<void> addTransformation(
    TransformationDraft d, {
    required int sortOrder,
  }) => _insert('transformations', {
    ..._transformationRow(d),
    'sort_order': sortOrder,
  });

  Future<void> updateTransformation(String id, TransformationDraft d) =>
      _update('transformations', id, _transformationRow(d));

  Future<void> deleteTransformation(String id) =>
      _delete('transformations', id);

  Future<void> moveTransformation(
    List<AdminTransformation> all,
    int from,
    int to,
  ) => _move('transformations', all, from, to, (t) => t.id, (t) => t.sortOrder);

  // ---- AMC tiers ----
  Future<List<AdminTier>> tiers() async =>
      (await _guard(() => fetchRows!('amc_tiers')))
          .map(AdminTier.fromJson)
          .toList();

  Map<String, dynamic> _tierRow(TierDraft d) {
    final err = d.validate();
    if (err != null) throw CmsAdminException(err);
    return d.toRow();
  }

  Future<void> addTier(TierDraft d, {required int sortOrder}) =>
      _insert('amc_tiers', {..._tierRow(d), 'sort_order': sortOrder});

  Future<void> updateTier(String id, TierDraft d) =>
      _update('amc_tiers', id, _tierRow(d));

  Future<void> deleteTier(String id) => _delete('amc_tiers', id);

  Future<void> moveTier(List<AdminTier> all, int from, int to) =>
      _move('amc_tiers', all, from, to, (t) => t.id, (t) => t.sortOrder);

  // ---- gallery ----
  Future<List<GalleryItem>> gallery() async =>
      (await _guard(() => fetchRows!('gallery_items')))
          .map(GalleryItem.fromRow)
          .toList();

  Map<String, dynamic> _galleryRow(GalleryDraft d) {
    final err = d.validate();
    if (err != null) throw CmsAdminException(err);
    return d.toRow();
  }

  Future<void> addGalleryItem(GalleryDraft d, {required int sortOrder}) =>
      _insert('gallery_items', {..._galleryRow(d), 'sort_order': sortOrder});

  Future<void> updateGalleryItem(String id, GalleryDraft d) =>
      _update('gallery_items', id, _galleryRow(d));

  Future<void> deleteGalleryItem(String id) => _delete('gallery_items', id);

  Future<void> moveGalleryItem(List<GalleryItem> all, int from, int to) =>
      _move('gallery_items', all, from, to, (g) => g.name, (g) => g.sortOrder);

  // ---- campaigns ----
  Future<List<Campaign>> campaigns() async =>
      (await _guard(() => fetchRows!('campaigns')))
          .map(Campaign.fromRow)
          .toList();

  Future<void> addCampaign(Campaign c, {required int sortOrder}) =>
      _insert('campaigns', {...c.toRow(), 'sort_order': sortOrder});

  Future<void> updateCampaign(String id, Campaign c) =>
      _update('campaigns', id, c.toRow());

  Future<void> deleteCampaign(String id) => _delete('campaigns', id);

  Future<void> moveCampaign(List<Campaign> all, int from, int to) =>
      _move('campaigns', all, from, to, (c) => c.id, (c) => c.sortOrder);

  /// How many leads came from each campaign, by campaign id.
  Future<Map<String, int>> campaignLeads(List<Campaign> all) async {
    final counts = await Future.wait([
      for (final c in all) countCampaignLeads!(c.id),
    ]);
    return {for (final (i, c) in all.indexed) c.id: counts[i]};
  }
}

final adminCmsRepositoryProvider = Provider<AdminCmsRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return AdminCmsRepository(
    fetchRows: (table) async {
      // The client sorts descending unless told otherwise.
      final rows = await client
          .from(table)
          .select()
          .order('sort_order', ascending: true)
          .order('id', ascending: true); // same order as the public site
      return List<Map<String, dynamic>>.from(rows);
    },
    insertRow: (table, row) async {
      await client.from(table).insert(row);
    },
    updateRow: (table, id, row) async {
      final rows = await client
          .from(table)
          .update(row)
          .eq('id', id)
          .select('id');
      return (rows as List).length;
    },
    deleteRow: (table, id) async {
      final rows = await client.from(table).delete().eq('id', id).select('id');
      return (rows as List).length;
    },
    fetchFounder: () =>
        client.from('founder_profile').select().eq('id', 1).maybeSingle(),
    upsertFounder: (row) async {
      await client.from('founder_profile').upsert(row);
    },
    fetchHomeVideo: () =>
        client.from('home_video').select().eq('id', 1).maybeSingle(),
    upsertHomeVideo: (row) async {
      await client.from('home_video').upsert(row);
    },
    fetchHomeHero: () =>
        client.from('home_hero').select().eq('id', 1).maybeSingle(),
    upsertHomeHero: (row) async {
      await client.from('home_hero').upsert(row);
    },
    countCampaignLeads: (id) =>
        client.from('client_inquiries').count().eq('campaign_id', id),
  );
});

final adminFounderProvider = FutureProvider<FounderDraft>(
  (ref) => ref.watch(adminCmsRepositoryProvider).founder(),
);

final adminHomeVideoProvider = FutureProvider<HomeVideo>(
  (ref) => ref.watch(adminCmsRepositoryProvider).homeVideo(),
);

final adminHomeHeroProvider = FutureProvider<HomeHero>(
  (ref) => ref.watch(adminCmsRepositoryProvider).homeHero(),
);

final adminMilestonesProvider = FutureProvider<List<AdminMilestone>>(
  (ref) => ref.watch(adminCmsRepositoryProvider).milestones(),
);
final adminPressProvider = FutureProvider<List<AdminPress>>(
  (ref) => ref.watch(adminCmsRepositoryProvider).press(),
);

final adminProjectsProvider = FutureProvider<List<AdminProject>>(
  (ref) => ref.watch(adminCmsRepositoryProvider).projects(),
);

final adminTransformationsProvider = FutureProvider<List<AdminTransformation>>(
  (ref) => ref.watch(adminCmsRepositoryProvider).transformations(),
);

final adminTiersProvider = FutureProvider<List<AdminTier>>(
  (ref) => ref.watch(adminCmsRepositoryProvider).tiers(),
);

final adminGalleryProvider = FutureProvider<List<GalleryItem>>(
  (ref) => ref.watch(adminCmsRepositoryProvider).gallery(),
);

final adminCampaignsProvider = FutureProvider<List<Campaign>>(
  (ref) => ref.watch(adminCmsRepositoryProvider).campaigns(),
);

/// Fresh each time the campaigns page opens. The page works without it.
final campaignLeadCountsProvider = FutureProvider.autoDispose<Map<String, int>>(
  (ref) async => ref
      .watch(adminCmsRepositoryProvider)
      .campaignLeads(await ref.watch(adminCampaignsProvider.future)),
);

/// Waits until [provider] has loaded again after a change. Until then the page
/// shows the old rows, and moving one of those would save outdated positions.
Future<void> waitForReload<T>(WidgetRef ref, FutureProvider<T> provider) async {
  try {
    await ref.read(provider.future).timeout(const Duration(seconds: 10));
  } catch (_) {
    // The list shows its own error.
  }
}

/// Reload the top of the public home page after an admin change.
void refreshPublicHomeHero(WidgetRef ref) => ref.invalidate(homeHeroProvider);

/// Reload the video on the public home page after an admin change.
void refreshPublicHomeVideo(WidgetRef ref) => ref.invalidate(homeVideoProvider);

/// Reload the public AMC page after an admin change.
void refreshPublicTiers(WidgetRef ref) => ref.invalidate(amcTiersProvider);

/// Reload the public before/after section after an admin change.
void refreshPublicTransformations(WidgetRef ref) =>
    ref.invalidate(transformationsProvider);

/// Reload the campaigns on the public site after an admin change.
void refreshPublicCampaigns(WidgetRef ref) => ref.invalidate(campaignsProvider);

/// Reload the public gallery after an admin change.
void refreshPublicGallery(WidgetRef ref) => ref.invalidate(galleryProvider);

/// Reload the public portfolio after an admin change.
void refreshPublicPortfolio(WidgetRef ref) => ref.invalidate(portfolioProvider);

/// Reload the public About page data after an admin change.
void refreshPublicAbout(WidgetRef ref) {
  ref.invalidate(founderProvider);
  ref.invalidate(milestonesProvider);
  ref.invalidate(pressProvider);
}
