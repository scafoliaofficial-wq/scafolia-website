import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase_client.dart';
import '../inventory/admin_inventory_repository.dart';
import '../inventory/admin_item.dart';

/// Local midnight at the start of [now]'s day.
DateTime startOfDay(DateTime now) => DateTime(now.year, now.month, now.day);

/// Local midnight of the Monday of [now]'s week.
DateTime startOfWeek(DateTime now) {
  final day = startOfDay(now);
  return day.subtract(Duration(days: day.weekday - DateTime.monday));
}

/// The numbers behind the dashboard cards. Each is fetched on its own, so one
/// failing leaves the other cards working.
class DashboardRepository {
  DashboardRepository({
    required this.countLeadsSince,
    required this.countPendingReviews,
    required this.countOrdersSince,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// Inquiries created at or after the given time.
  final Future<int> Function(DateTime since) countLeadsSince;
  final Future<int> Function() countPendingReviews;

  /// Orders that are not cancelled, created at or after the given time.
  final Future<int> Function(DateTime since) countOrdersSince;
  final DateTime Function() _now;

  Future<int> leadsToday() => countLeadsSince(startOfDay(_now()));
  Future<int> pendingReviews() => countPendingReviews();
  Future<int> ordersThisWeek() => countOrdersSince(startOfWeek(_now()));
}

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return DashboardRepository(
    countLeadsSince: (since) => client
        .from('client_inquiries')
        .count()
        .gte('created_at', since.toUtc().toIso8601String()),
    countPendingReviews: () =>
        client.from('reviews').count().eq('status', 'pending'),
    countOrdersSince: (since) => client
        .from('orders')
        .count()
        .gte('created_at', since.toUtc().toIso8601String())
        .neq('status', 'cancelled'),
  );
});

final leadsTodayProvider = FutureProvider<int>(
  (ref) => ref.watch(dashboardRepositoryProvider).leadsToday(),
);
final pendingReviewsProvider = FutureProvider<int>(
  (ref) => ref.watch(dashboardRepositoryProvider).pendingReviews(),
);
final ordersThisWeekProvider = FutureProvider<int>(
  (ref) => ref.watch(dashboardRepositoryProvider).ordersThisWeek(),
);

/// Items that are low or out of stock (same rule as the inventory list).
typedef StockCounts = ({int low, int out});

final stockCountsProvider = FutureProvider<StockCounts>((ref) async {
  final items = await ref.watch(adminItemsProvider.future);
  var low = 0, out = 0;
  for (final i in items) {
    switch (i.stockLevel) {
      case StockLevel.low:
        low++;
      case StockLevel.out:
        out++;
      case StockLevel.ok:
        break;
    }
  }
  return (low: low, out: out);
});
