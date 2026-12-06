import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/catalog/catalog_models.dart';
import 'package:goldfish_aquarium/features/catalog/widgets/item_card.dart';
import 'package:goldfish_aquarium/features/catalog/widgets/stock_badge.dart';
import 'package:goldfish_aquarium/features/catalog/widgets/trust_badge_chip.dart';
import 'package:goldfish_aquarium/shared/app_network_image.dart';
import 'package:material_ui/material_ui.dart';

CatalogItem item({
  String name = 'Red Oranda',
  double? price = 450,
  List<String> badges = const ['Captive-Bred'],
  StockStatus stock = StockStatus.inStock,
}) => CatalogItem(
  id: 'i1',
  name: name,
  slug: 'red-oranda',
  kind: ItemKind.livestock,
  basePrice: price,
  badges: badges,
  stockStatus: stock,
);

Widget host(Widget child, {double width = 220}) => MaterialApp(
  home: Scaffold(
    body: Center(
      child: SizedBox(width: width, child: child),
    ),
  ),
);

void main() {
  testWidgets('shows name, badge, price and stock', (tester) async {
    await tester.pumpWidget(host(ItemCard(item: item())));
    expect(find.text('Red Oranda'), findsOneWidget);
    expect(find.byType(TrustBadgeChip), findsOneWidget);
    expect(find.text('₹450'), findsOneWidget);
    expect(find.text('In stock'), findsOneWidget);
  });

  testWidgets('variants make the price "From"', (tester) async {
    final variants = [
      const Variant(
        id: 'a',
        itemId: 'i1',
        label: '2in',
        price: 300,
        stockStatus: StockStatus.inStock,
      ),
      const Variant(
        id: 'b',
        itemId: 'i1',
        label: '5in',
        price: 900,
        stockStatus: StockStatus.inStock,
      ),
    ];
    await tester.pumpWidget(
      host(ItemCard(item: item(price: null), variants: variants)),
    );
    expect(find.text('From ₹300'), findsOneWidget);
  });

  testWidgets('no badges and no price: no chip row, Price on Request', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(ItemCard(item: item(price: null, badges: const []))),
    );
    expect(find.byType(TrustBadgeChip), findsNothing);
    expect(find.text('Price on Request'), findsOneWidget);
  });

  testWidgets('out of stock is labelled and image dimmed', (tester) async {
    await tester.pumpWidget(
      host(ItemCard(item: item(stock: StockStatus.outOfStock))),
    );
    expect(find.text('Out of stock'), findsOneWidget);
    expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, lessThan(1));
  });

  testWidgets('no image url shows the placeholder, not a request', (
    tester,
  ) async {
    await tester.pumpWidget(host(ItemCard(item: item())));
    expect(find.byType(ImageErrorBox), findsOneWidget);
  });

  testWidgets('tapping calls onTap', (tester) async {
    var taps = 0;
    await tester.pumpWidget(host(ItemCard(item: item(), onTap: () => taps++)));
    await tester.tap(find.byType(ItemCard));
    expect(taps, 1);
  });

  testWidgets('long name and many badges do not overflow a narrow card', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        ItemCard(
          item: item(
            name: 'An extremely long fancy goldfish name that wraps over many lines of text',
            badges: const [
              'Quarantined (30-Day Protocol)',
              'Captive-Bred',
              'Limited Import',
            ],
          ),
        ),
        width: 160,
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('StockBadge is the one from CAT-04', (tester) async {
    await tester.pumpWidget(
      host(ItemCard(item: item(stock: StockStatus.lowStock))),
    );
    expect(find.byType(StockBadge), findsOneWidget);
    expect(find.text('Only a few left'), findsOneWidget);
  });
}
