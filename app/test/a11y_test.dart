import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/catalog/widgets/image_carousel.dart';
import 'package:goldfish_aquarium/features/cms/before_after_slider.dart';
import 'package:goldfish_aquarium/features/reviews/review_models.dart';
import 'package:goldfish_aquarium/features/reviews/widgets/review_carousel.dart';
import 'package:goldfish_aquarium/features/reviews/widgets/star_rating.dart';
import 'package:goldfish_aquarium/shared/form_error.dart';
import 'package:material_ui/material_ui.dart';

Widget host(Widget child) => MaterialApp(
  home: Scaffold(
    body: Center(child: SizedBox(width: 400, child: child)),
  ),
);

Future<void> key(WidgetTester tester, LogicalKeyboardKey k) async {
  await tester.sendKeyEvent(k);
  await tester.pumpAndSettle();
}

List<Review> reviews(int n) => [
  for (var i = 0; i < n; i++)
    Review(
      id: 'r$i',
      clientName: 'Client $i',
      locationCity: 'Pune',
      serviceTag: 'Custom Aquarium Build',
      rating: 5,
      comment: 'Great work $i',
      createdAt: DateTime(2026, 1, 1),
    ),
];

Finder semanticsWith({String? label, String? value}) => find.byWidgetPredicate(
  (w) =>
      w is Semantics &&
      (label == null || w.properties.label == label) &&
      (value == null || w.properties.value == value),
);

void main() {
  group('image carousel', () {
    List<CarouselImage> imgs(int n) => [
      for (var i = 0; i < n; i++)
        CarouselImage(url: 'https://cdn.test/$i.webp', alt: 'Photo $i'),
    ];

    testWidgets('Tab reaches an image, Right/Left arrows change it', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(host(ImageCarousel(images: imgs(3))));
      await key(tester, LogicalKeyboardKey.tab);
      expect(find.bySemanticsLabel('Image 1 of 3'), findsOneWidget);
      await key(tester, LogicalKeyboardKey.arrowRight);
      expect(find.bySemanticsLabel('Image 2 of 3'), findsOneWidget);
      await key(tester, LogicalKeyboardKey.arrowLeft);
      expect(find.bySemanticsLabel('Image 1 of 3'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('arrow keys stop at the ends without error', (tester) async {
      await tester.pumpWidget(host(ImageCarousel(images: imgs(2))));
      await key(tester, LogicalKeyboardKey.tab);
      await key(tester, LogicalKeyboardKey.arrowLeft);
      await key(tester, LogicalKeyboardKey.arrowRight);
      await key(tester, LogicalKeyboardKey.arrowRight);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Enter on a focused image opens the zoom view', (tester) async {
      await tester.pumpWidget(host(ImageCarousel(images: imgs(2))));
      await key(tester, LogicalKeyboardKey.tab);
      await key(tester, LogicalKeyboardKey.enter);
      expect(find.byType(InteractiveViewer), findsOneWidget);
    });

    testWidgets('the image is announced as a button with a hint', (
      tester,
    ) async {
      await tester.pumpWidget(host(ImageCarousel(images: imgs(2))));
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              w.properties.button == true &&
              w.properties.hint == 'Opens a larger view',
        ),
        findsWidgets,
      );
    });
  });

  group('review carousel', () {
    testWidgets('the region and each review say where they are', (
      tester,
    ) async {
      await tester.pumpWidget(host(ReviewCarousel(reviews: reviews(3))));
      expect(semanticsWith(label: 'Customer reviews'), findsOneWidget);
      expect(semanticsWith(label: 'Review 1 of 3'), findsOneWidget);
    });

    testWidgets('arrow keys move between reviews once a control has focus', (
      tester,
    ) async {
      await tester.pumpWidget(host(ReviewCarousel(reviews: reviews(3))));
      // The first focusable control is "Next review" (Previous is disabled).
      await key(tester, LogicalKeyboardKey.tab);
      await key(tester, LogicalKeyboardKey.arrowRight);
      expect(find.text('Great work 1'), findsOneWidget);
      await key(tester, LogicalKeyboardKey.arrowLeft);
      expect(find.text('Great work 0'), findsOneWidget);
    });

    testWidgets('a single review has no arrow handling and no error', (
      tester,
    ) async {
      await tester.pumpWidget(host(ReviewCarousel(reviews: reviews(1))));
      await key(tester, LogicalKeyboardKey.arrowRight);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the dots are hidden from screen readers', (tester) async {
      await tester.pumpWidget(host(ReviewCarousel(reviews: reviews(3))));
      expect(
        find.descendant(
          of: find.byType(ReviewCarousel),
          matching: find.byType(ExcludeSemantics),
        ),
        findsWidgets,
      );
    });
  });

  group('before/after slider', () {
    Widget slider() => host(
      const BeforeAfterSlider(
        before: ColoredBox(color: Colors.red),
        after: ColoredBox(color: Colors.blue),
      ),
    );
    double handleX(WidgetTester t) =>
        t.getCenter(find.byKey(const Key('slider-handle'))).dx;
    double left(WidgetTester t) =>
        t.getTopLeft(find.byKey(const Key('before-after-slider'))).dx;

    testWidgets('no focus ring until it has focus; Tab shows it', (
      tester,
    ) async {
      await tester.pumpWidget(slider());
      expect(find.byKey(const Key('slider-focus-ring')), findsNothing);
      await key(tester, LogicalKeyboardKey.tab);
      expect(find.byKey(const Key('slider-focus-ring')), findsOneWidget);
    });

    testWidgets('Home and End jump to the ends', (tester) async {
      await tester.pumpWidget(slider());
      await key(tester, LogicalKeyboardKey.tab);
      await key(tester, LogicalKeyboardKey.home);
      expect(handleX(tester), closeTo(left(tester), 1));
      await key(tester, LogicalKeyboardKey.end);
      expect(handleX(tester), closeTo(left(tester) + 400, 1));
    });

    testWidgets('arrow keys still nudge it', (tester) async {
      await tester.pumpWidget(slider());
      await key(tester, LogicalKeyboardKey.tab);
      final before = handleX(tester);
      await key(tester, LogicalKeyboardKey.arrowRight);
      expect(handleX(tester), greaterThan(before));
    });

    testWidgets('it is announced as a focusable slider', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(slider());
      expect(
        find.bySemanticsLabel('Before and after comparison'),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('forms', () {
    testWidgets('star rating input is one labelled group with its value', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(StarRatingInput(value: 0, onChanged: (_) {})),
      );
      expect(
        semanticsWith(label: 'Rating', value: 'Not chosen yet'),
        findsOneWidget,
      );
      await tester.pumpWidget(
        host(StarRatingInput(value: 3, onChanged: (_) {})),
      );
      expect(
        semanticsWith(label: 'Rating', value: '3 out of 5'),
        findsOneWidget,
      );
    });

    testWidgets('each star can be reached and activated with the keyboard', (
      tester,
    ) async {
      var picked = 0;
      await tester.pumpWidget(
        host(StarRatingInput(value: 0, onChanged: (v) => picked = v)),
      );
      await key(tester, LogicalKeyboardKey.tab); // star 1
      await key(tester, LogicalKeyboardKey.tab); // star 2
      await key(tester, LogicalKeyboardKey.enter);
      expect(picked, 2);
    });

    testWidgets('form errors are live regions that show their text', (
      tester,
    ) async {
      await tester.pumpWidget(host(const FormErrorText('Something failed')));
      expect(find.text('Something failed'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.liveRegion == true,
        ),
        findsOneWidget,
      );
    });
  });
}
