import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/reviews/widgets/star_rating.dart';
import 'package:material_ui/material_ui.dart';

Widget wrap(Widget w) => MaterialApp(
  home: Scaffold(body: Center(child: w)),
);

int count(WidgetTester t, IconData icon) =>
    t.widgetList<Icon>(find.byType(Icon)).where((i) => i.icon == icon).length;

void main() {
  testWidgets('display: 4 stars', (tester) async {
    await tester.pumpWidget(wrap(const StarRating(rating: 4)));
    expect(count(tester, Icons.star), 4);
    expect(count(tester, Icons.star_border), 1);
    expect(find.bySemanticsLabel('Rated 4 out of 5'), findsOneWidget);
  });

  testWidgets('display: 4.5 shows a half star', (tester) async {
    await tester.pumpWidget(wrap(const StarRating(rating: 4.5)));
    expect(count(tester, Icons.star), 4);
    expect(count(tester, Icons.star_half), 1);
    expect(count(tester, Icons.star_border), 0);
  });

  testWidgets('display: values outside 0-5 are clamped', (tester) async {
    await tester.pumpWidget(wrap(const StarRating(rating: 9)));
    expect(count(tester, Icons.star), 5);
    await tester.pumpWidget(wrap(const StarRating(rating: -1)));
    expect(count(tester, Icons.star_border), 5);
  });

  testWidgets('input: tapping a star reports its number', (tester) async {
    var value = 0;
    await tester.pumpWidget(
      wrap(
        StatefulBuilder(
          builder: (context, setState) => StarRatingInput(
            value: value,
            onChanged: (v) => setState(() => value = v),
          ),
        ),
      ),
    );
    expect(count(tester, Icons.star), 0);
    await tester.tap(find.byKey(const Key('star-3')));
    await tester.pump();
    expect(value, 3);
    expect(count(tester, Icons.star), 3);
    expect(count(tester, Icons.star_border), 2);
  });
}
