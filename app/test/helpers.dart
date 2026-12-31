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
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A catalog with nothing in it (or the given rows), so no test hits the network.
class FakeCatalogSource implements CatalogSource {
  FakeCatalogSource({
    this.categoryRows = const [],
    this.itemRows = const [],
    this.imageRows = const [],
    this.variantRowsForList = const [],
    this.failItems = false,
  });

  final List<Map<String, dynamic>> categoryRows;
  final List<Map<String, dynamic>> itemRows;
  final List<Map<String, dynamic>> imageRows;
  final List<Map<String, dynamic>> variantRowsForList;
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

  @override
  Future<List<Map<String, dynamic>>> variantsForItems(List<String> ids) async =>
      variantRowsForList;
}

/// Overrides that keep widget tests off the network.
List<Override> fakeBackendOverrides({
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
];

/// Drags the handle of admin list row [row] up (negative) or down by [dy].
Future<void> dragRow(WidgetTester tester, Finder row, double dy) async {
  final handle = find.descendant(
    of: row,
    matching: find.byIcon(Icons.drag_indicator),
  );
  final finger = await tester.startGesture(tester.getCenter(handle));
  await tester.pump(const Duration(milliseconds: 100));
  for (var i = 0; i < 10; i++) {
    await finger.moveBy(Offset(0, dy / 10));
    await tester.pump(const Duration(milliseconds: 50));
  }
  await finger.up();
  await tester.pumpAndSettle();
}
