import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase_client.dart';
import 'forecast_row.dart';

/// Reads the `stock_forecast` view (admin only: the view is not readable by visitors).
class ForecastRepository {
  ForecastRepository(this._fetch);
  final Future<List<Map<String, dynamic>>> Function() _fetch;

  Future<List<ForecastRow>> forecast() async =>
      (await _fetch()).map(ForecastRow.fromJson).toList();
}

final forecastRepositoryProvider = Provider<ForecastRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return ForecastRepository(() async {
    final rows = await client.from('stock_forecast').select();
    return List<Map<String, dynamic>>.from(rows);
  });
});

final forecastProvider = FutureProvider<List<ForecastRow>>(
  (ref) => ref.watch(forecastRepositoryProvider).forecast(),
);
