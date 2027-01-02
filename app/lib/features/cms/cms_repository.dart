import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase_client.dart';
import '../campaigns/campaign.dart';
import '../gallery/gallery_items.dart';
import '../gallery/gallery_models.dart';
import 'cms_models.dart';
import 'home_hero.dart';
import 'home_video.dart';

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

  /// The home page video. Falls back to the one shipped with the website, so
  /// a failed load never leaves a hole in the page.
  Future<HomeVideo> homeVideo() async {
    try {
      final rows = await _fetch('home_video');
      return HomeVideo.fromRow(rows.isEmpty ? null : rows.first);
    } catch (_) {
      return const HomeVideo.builtIn();
    }
  }

  /// What fills the top of the home page. Falls back to the original photo.
  Future<HomeHero> homeHero() async {
    try {
      final rows = await _fetch('home_hero');
      return HomeHero.fromRow(rows.isEmpty ? null : rows.first);
    } catch (_) {
      return const HomeHero();
    }
  }

  /// The gallery as arranged in the admin. Falls back to the pictures shipped
  /// with the website when it cannot be loaded.
  Future<List<GalleryItem>> gallery() async {
    try {
      final rows = await _fetch('gallery_items');
      return rows.map(GalleryItem.fromRow).toList();
    } catch (_) {
      return galleryItems;
    }
  }

  /// Campaigns in the admin's order. None when they cannot be loaded, so a
  /// failure never gets in the way of the rest of the site.
  Future<List<Campaign>> campaigns() async {
    try {
      final rows = await _fetch('campaigns', publishedOnly: true);
      return rows.map(Campaign.fromRow).toList();
    } catch (_) {
      return const [];
    }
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

const _singleRow = {'founder_profile', 'home_video', 'home_hero'};

final cmsRepositoryProvider = Provider<CmsRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return CmsRepository((table, {publishedOnly = false}) async {
    var q = client.from(table).select();
    if (publishedOnly) q = q.eq('is_published', true);
    // The single-row tables have no sort_order column.
    final rows = _singleRow.contains(table)
        ? await q
        // The client sorts descending unless told otherwise. The id settles
        // equal positions, so the admin and the public site always agree.
        : await q
              .order('sort_order', ascending: true)
              .order('id', ascending: true);
    return List<Map<String, dynamic>>.from(rows);
  });
});

final founderProvider = FutureProvider<FounderProfile?>(
  (ref) => ref.watch(cmsRepositoryProvider).founder(),
);
final homeVideoProvider = FutureProvider<HomeVideo>(
  (ref) => ref.watch(cmsRepositoryProvider).homeVideo(),
);
final homeHeroProvider = FutureProvider<HomeHero>(
  (ref) => ref.watch(cmsRepositoryProvider).homeHero(),
);
final galleryProvider = FutureProvider<List<GalleryItem>>(
  (ref) => ref.watch(cmsRepositoryProvider).gallery(),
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
