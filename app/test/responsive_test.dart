import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/core/responsive.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('screenSizeFor uses the documented breakpoints', () {
    expect(screenSizeFor(320), ScreenSize.mobile);
    expect(screenSizeFor(599.9), ScreenSize.mobile);
    expect(screenSizeFor(600), ScreenSize.tablet);
    expect(screenSizeFor(1023.9), ScreenSize.tablet);
    expect(screenSizeFor(1024), ScreenSize.desktop);
    expect(screenSizeFor(2560), ScreenSize.desktop);
  });

  Future<void> pumpAt(WidgetTester tester, double width, Widget child) async {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
  }

  testWidgets('responsive() picks values with fallbacks', (tester) async {
    late String result;
    final probe = Builder(
      builder: (context) {
        result = context.responsive(mobile: 'm', desktop: 'd');
        return const SizedBox();
      },
    );

    await pumpAt(tester, 400, probe);
    expect(result, 'm');
    await pumpAt(tester, 800, probe); // tablet not given -> mobile
    expect(result, 'm');
    await pumpAt(tester, 1400, probe);
    expect(result, 'd');
  });

  testWidgets('ResponsiveContainer caps width and pads per size', (
    tester,
  ) async {
    const key = Key('content');
    const content = SizedBox(key: key, height: 10, width: double.infinity);

    await pumpAt(tester, 400, const ResponsiveContainer(child: content));
    expect(tester.getSize(find.byKey(key)).width, 400 - 32); // 16 each side

    await pumpAt(tester, 2000, const ResponsiveContainer(child: content));
    expect(
      tester.getSize(find.byKey(key)).width,
      1200 - 64,
    ); // capped, 32 each side
    expect(tester.getTopLeft(find.byKey(key)).dx, (2000 - 1200) / 2 + 32);
  });
}
