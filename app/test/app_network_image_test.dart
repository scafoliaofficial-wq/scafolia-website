import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/shared/app_network_image.dart';
import 'package:material_ui/material_ui.dart';

Widget host(Widget child) => MaterialApp(
  home: Scaffold(body: SizedBox(width: 200, height: 200, child: child)),
);

void main() {
  testWidgets('null url shows the error box and makes no request', (
    tester,
  ) async {
    await tester.pumpWidget(host(const AppNetworkImage(url: null)));
    expect(find.byType(ImageErrorBox), findsOneWidget);
    expect(find.byType(CachedNetworkImage), findsNothing);
  });

  testWidgets('empty url behaves like null', (tester) async {
    await tester.pumpWidget(host(const AppNetworkImage(url: '')));
    expect(find.byType(ImageErrorBox), findsOneWidget);
  });

  testWidgets('a real url uses CachedNetworkImage with the url', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(const AppNetworkImage(url: 'https://cdn.test/a.webp')),
    );
    final img = tester.widget<CachedNetworkImage>(
      find.byType(CachedNetworkImage),
    );
    expect(img.imageUrl, 'https://cdn.test/a.webp');
    expect(img.fit, BoxFit.cover);
  });

  testWidgets('aspectRatio wraps the image', (tester) async {
    await tester.pumpWidget(
      host(const AppNetworkImage(url: null, aspectRatio: 2)),
    );
    expect(tester.widget<AspectRatio>(find.byType(AspectRatio)).aspectRatio, 2);
  });

  testWidgets('semantic label is exposed', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      host(
        const AppNetworkImage(url: null, semanticLabel: 'Red oranda goldfish'),
      ),
    );
    expect(find.bySemanticsLabel('Red oranda goldfish'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('placeholder and error box render', (tester) async {
    await tester.pumpWidget(host(const ImagePlaceholder()));
    expect(find.byType(ImagePlaceholder), findsOneWidget);
    await tester.pumpWidget(host(const ImageErrorBox()));
    expect(find.byIcon(Icons.image_not_supported_outlined), findsOneWidget);
  });
}
