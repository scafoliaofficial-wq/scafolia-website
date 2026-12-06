import 'dart:ui' show PointerDeviceKind;

import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/catalog/widgets/image_carousel.dart';
import 'package:goldfish_aquarium/shared/app_network_image.dart';
import 'package:material_ui/material_ui.dart';

List<CarouselImage> imgs(int n) => [
  for (var i = 0; i < n; i++)
    CarouselImage(url: 'https://cdn.test/$i.webp', alt: 'Photo $i'),
];

Widget host(Widget child) => MaterialApp(
  home: Scaffold(
    body: Center(child: SizedBox(width: 400, child: child)),
  ),
);

Finder get next => find.byTooltip('Next image');
Finder get prev => find.byTooltip('Previous image');

void main() {
  testWidgets('no images shows the placeholder, no controls', (tester) async {
    await tester.pumpWidget(host(const ImageCarousel(images: [])));
    expect(find.byType(ImageErrorBox), findsOneWidget);
    expect(next, findsNothing);
  });

  testWidgets('one image: no arrows or dots', (tester) async {
    await tester.pumpWidget(host(ImageCarousel(images: imgs(1))));
    expect(next, findsNothing);
    expect(prev, findsNothing);
    expect(find.byKey(const ValueKey('dot-0')), findsNothing);
  });

  testWidgets('several images: one dot each, only Next on the first', (
    tester,
  ) async {
    await tester.pumpWidget(host(ImageCarousel(images: imgs(3))));
    for (var i = 0; i < 3; i++) {
      expect(find.byKey(ValueKey('dot-$i')), findsOneWidget);
    }
    expect(next, findsOneWidget);
    expect(prev, findsNothing);
  });

  testWidgets('Next and Previous move between images and hide at the ends', (
    tester,
  ) async {
    await tester.pumpWidget(host(ImageCarousel(images: imgs(3))));
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(prev, findsOneWidget);
    expect(next, findsOneWidget);

    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(next, findsNothing); // last image
    expect(prev, findsOneWidget);

    await tester.tap(prev);
    await tester.pumpAndSettle();
    expect(next, findsOneWidget);
  });

  testWidgets('swiping left goes to the next image', (tester) async {
    await tester.pumpWidget(host(ImageCarousel(images: imgs(2))));
    expect(prev, findsNothing);
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(prev, findsOneWidget);
    expect(next, findsNothing);
  });

  testWidgets('mouse drag also swipes', (tester) async {
    await tester.pumpWidget(host(ImageCarousel(images: imgs(2))));
    final g = await tester.startGesture(
      tester.getCenter(find.byType(PageView)),
      kind: PointerDeviceKind.mouse,
    );
    await g.moveBy(const Offset(-100, 0));
    await tester.pump();
    await g.moveBy(const Offset(-200, 0));
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
    expect(prev, findsOneWidget);
  });

  testWidgets('tapping an image opens a zoom view that can be closed', (
    tester,
  ) async {
    await tester.pumpWidget(host(ImageCarousel(images: imgs(2))));
    await tester.tap(find.byType(PageView));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsNothing);
  });

  testWidgets('screen reader gets the position', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(host(ImageCarousel(images: imgs(3))));
    expect(find.bySemanticsLabel('Image 1 of 3'), findsOneWidget);
    handle.dispose();
  });
}
