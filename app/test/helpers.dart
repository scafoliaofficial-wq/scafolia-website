import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:goldfish_aquarium/core/media/media_url.dart';
import 'package:goldfish_aquarium/features/catalog/catalog_repository.dart';
import 'package:goldfish_aquarium/features/admin/admin_guard.dart';
import 'package:goldfish_aquarium/features/admin/analytics/forecast_repository.dart';
import 'package:goldfish_aquarium/features/admin/dashboard/dashboard_repository.dart';
import 'package:goldfish_aquarium/features/admin/inventory/admin_inventory_repository.dart';
import 'package:goldfish_aquarium/features/admin/leads/leads_repository.dart';
import 'package:goldfish_aquarium/features/admin/cms/admin_cms_repository.dart';
import 'package:goldfish_aquarium/features/admin/orders/orders_repository.dart';
import 'package:goldfish_aquarium/features/admin/reviews/admin_reviews_repository.dart';
import 'package:goldfish_aquarium/features/admin/mfa_repository.dart';
import 'package:goldfish_aquarium/features/cms/cms_repository.dart';
import 'package:goldfish_aquarium/features/reviews/review_repository.dart';
import 'package:goldfish_aquarium/features/theme/theme_provider.dart';
import 'package:goldfish_aquarium/features/theme/theme_repository.dart';

Map<String, dynamic> themeRow({
  String name = 'Ocean',
  String primary = '#0284C7',
}) => {
  'id': 1,
  'theme_name': name,
  'primary_color': primary,
  'primary_hover': '#0369A1',
  'accent_color': '#F59E0B',
  'surface_color': '#FFFFFF',
  'background_color': '#F8FAFC',
  'text_primary': '#0F172A',
};

/// A catalog with nothing in it (or the given rows), so no test hits the network.
class FakeCatalogSource implements CatalogSource {
  FakeCatalogSource({
    this.categoryRows = const [],
    this.itemRows = const [],
    this.imageRows = const [],
    this.failItems = false,
  });

  final List<Map<String, dynamic>> categoryRows;
  final List<Map<String, dynamic>> itemRows;
  final List<Map<String, dynamic>> imageRows;
  bool failItems;
  final itemQueries = <Map<String, String?>>[];
  final featuredQueries = <int?>[];

  @override
  Future<List<Map<String, dynamic>>> categories() async => categoryRows;

  @override
  Future<List<Map<String, dynamic>>> items({
    String? categoryId,
    String? kind,
    String? namePattern,
    int? limit,
    bool newestFirst = false,
  }) async {
    if (newestFirst) {
      featuredQueries.add(limit);
    } else {
      itemQueries.add({
        'categoryId': categoryId,
        'kind': kind,
        'namePattern': namePattern,
      });
    }
    if (failItems) throw StateError('offline');
    return itemRows;
  }

  @override
  Future<Map<String, dynamic>?> itemById(String id) async => null;

  @override
  Future<Map<String, dynamic>?> itemBySlug(String slug) async => null;

  @override
  Future<List<Map<String, dynamic>>> variants(String itemId) async => [];

  @override
  Future<List<Map<String, dynamic>>> images(String itemId) async => [];

  @override
  Future<List<Map<String, dynamic>>> imagesForItems(List<String> ids) async =>
      imageRows;
}

/// Overrides that keep widget tests off the network. Push theme updates with
/// [changes].add(themeRow(...)).
List<Override> fakeBackendOverrides({
  StreamController<Map<String, dynamic>>? changes,
  CatalogSource? catalog,
  List<Map<String, dynamic>> reviewRows = const [],
  CmsFetch? cmsFetch,
  AdminItemRows? adminItems,
  AdminGate? adminGate,
  Stream<Object?>? authChanges,
  Stream<List<Map<String, dynamic>>>? unread,
}) => [
  catalogRepositoryProvider.overrideWithValue(
    CatalogRepository(catalog ?? FakeCatalogSource()),
  ),
  // Tests act as a fully verified admin unless they override this.
  adminGateProvider.overrideWithValue(
    adminGate ??
        AdminGate(
          userId: () => 'admin-1',
          fetchIsAdmin: () async => true,
          mfaState: () => MfaState.verified,
        ),
  ),
  if (authChanges != null) authChangesProvider.overrideWithValue(authChanges),
  dashboardRepositoryProvider.overrideWithValue(
    DashboardRepository(
      countLeadsSince: (_) async => 0,
      countPendingReviews: () async => 0,
      countOrdersSince: (_) async => 0,
    ),
  ),
  leadsRepositoryProvider.overrideWithValue(LeadsRepository((_) async => [])),
  unreadLeadRowsProvider.overrideWithValue(unread ?? Stream.value(const [])),
  adminReviewsRepositoryProvider.overrideWithValue(
    AdminReviewsRepository((_) async => []),
  ),
  adminCmsRepositoryProvider.overrideWithValue(
    AdminCmsRepository(
      fetchRows: (_) async => [],
      fetchFounder: () async => null,
    ),
  ),
  ordersRepositoryProvider.overrideWithValue(
    OrdersRepository(fetchOrders: (_) async => []),
  ),
  forecastRepositoryProvider.overrideWithValue(
    ForecastRepository(() async => []),
  ),
  adminInventoryRepositoryProvider.overrideWithValue(
    AdminInventoryRepository(adminItems ?? () async => []),
  ),
  cmsRepositoryProvider.overrideWithValue(
    CmsRepository(cmsFetch ?? (table, {publishedOnly = false}) async => []),
  ),
  reviewRepositoryProvider.overrideWithValue(
    ReviewRepository(
      fetchApproved: () async => reviewRows,
      insert: (_) async {},
    ),
  ),
  mediaUrlProvider.overrideWithValue((path) => 'https://cdn.test/$path'),
  themeRepositoryProvider.overrideWithValue(
    ThemeRepository(() async => themeRow()),
  ),
  themeChangesProvider.overrideWithValue(
    changes?.stream ?? const Stream.empty(),
  ),
];
