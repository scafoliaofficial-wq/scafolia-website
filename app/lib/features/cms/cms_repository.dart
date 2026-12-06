import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase_client.dart';
import 'cms_models.dart';

/// Reads rows of [table] in `sort_order`. [publishedOnly] adds `is_published = true`.
typedef CmsFetch = Future<List<Map<String, dynamic>>> Function(
  String table, {
  bool publishedOnly,
});

/// Public, read-only access to the CMS tables (founder, milestones, press,
/// portfolio, transformations, AMC tiers).
class CmsRepository {
  CmsRepository(this._fetch);
  final CmsFetch _fetch;

  /// The single founder row, or null when it is missing or still empty.
  Future<FounderProfile?> founder() async {
    final rows = await _fetch('founder_profile');
    if (rows.isEmpty) return null;
    final f = FounderProfile.fromJson(rows.first);
    return f.isEmpty ? null : f;
  }

  Future<List<Milestone>> milestones() async =>
      (await _fetch('milestones')).map(Milestone.fromJson).toList();

  Future<List<PressHighlight>> press() async =>
      (await _fetch('press_highlights')).map(PressHighlight.fromJson).toList();

  Future<List<PortfolioProject>> portfolio({PortfolioStyle? style}) async {
    final all = (await _fetch(
      'portfolio_projects',
      publishedOnly: true,
    )).map(PortfolioProject.fromJson).toList();
    return style == null ? all : all.where((p) => p.style == style).toList();
  }

  Future<List<Transformation>> transformations() async => (await _fetch(
    'transformations',
    publishedOnly: true,
  )).map(Transformation.fromJson).toList();

  Future<List<AmcTier>> amcTiers() async => (await _fetch(
    'amc_tiers',
    publishedOnly: true,
  )).map(AmcTier.fromJson).toList();
}

final cmsRepositoryProvider = Provider<CmsRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return CmsRepository((table, {publishedOnly = false}) async {
    var q = client.from(table).select();
    if (publishedOnly) q = q.eq('is_published', true);
    // founder_profile has no sort_order column.
    final rows = table == 'founder_profile'
        ? await q
        : await q.order('sort_order');
    return List<Map<String, dynamic>>.from(rows);
  });
});

final founderProvider = FutureProvider<FounderProfile?>(
  (ref) => ref.watch(cmsRepositoryProvider).founder(),
);
final milestonesProvider = FutureProvider<List<Milestone>>(
  (ref) => ref.watch(cmsRepositoryProvider).milestones(),
);
final pressProvider = FutureProvider<List<PressHighlight>>(
  (ref) => ref.watch(cmsRepositoryProvider).press(),
);

/// Portfolio projects, optionally only one style.
final portfolioProvider =
    FutureProvider.family<List<PortfolioProject>, PortfolioStyle?>(
      (ref, style) => ref.watch(cmsRepositoryProvider).portfolio(style: style),
    );
final transformationsProvider = FutureProvider<List<Transformation>>(
  (ref) => ref.watch(cmsRepositoryProvider).transformations(),
);
final amcTiersProvider = FutureProvider<List<AmcTier>>(
  (ref) => ref.watch(cmsRepositoryProvider).amcTiers(),
);
