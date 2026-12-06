import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/catalog/catalog_models.dart';
import 'package:goldfish_aquarium/features/catalog/widgets/stock_badge.dart';
import 'package:material_ui/material_ui.dart';

Widget host(StockStatus s) => MaterialApp(
  home: Scaffold(body: StockBadge(status: s)),
);

void main() {
  for (final (status, label) in [
    (StockStatus.inStock, 'In stock'),
    (StockStatus.lowStock, 'Only a few left'),
    (StockStatus.outOfStock, 'Out of stock'),
  ]) {
    testWidgets('shows "$label" for $status', (tester) async {
      await tester.pumpWidget(host(status));
      expect(find.text(label), findsOneWidget);
    });
  }

  test('each state has a distinct color and icon', () {
    final styles = StockStatus.values.map(StockBadgeStyle.of).toList();
    expect({for (final s in styles) s.background}.length, 3);
    expect({for (final s in styles) s.icon}.length, 3);
  });

  test('text contrast on the fill is at least 4.5:1 (WCAG AA)', () {
    double ratio(Color a, Color b) {
      final la = a.computeLuminance(), lb = b.computeLuminance();
      final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
      return (hi + 0.05) / (lo + 0.05);
    }

    for (final status in StockStatus.values) {
      final s = StockBadgeStyle.of(status);
      expect(
        ratio(s.foreground, s.background),
        greaterThanOrEqualTo(4.5),
        reason: '$status',
      );
    }
  });
}
