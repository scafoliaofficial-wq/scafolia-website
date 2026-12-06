import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/cms/before_after_slider.dart';
import 'package:material_ui/material_ui.dart';

Future<void> pump(WidgetTester tester, {double initial = 0.5}) =>
    tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 400,
              child: BeforeAfterSlider(
                initial: initial,
                before: const ColoredBox(color: Colors.red),
                after: const ColoredBox(color: Colors.blue),
              ),
            ),
          ),
        ),
      ),
    );

/// Handle centre x relative to the slider's left edge (slider is 400 wide).
double handleX(WidgetTester tester) {
  final slider = tester
      .getTopLeft(find.byKey(const Key('before-after-slider')))
      .dx;
  return tester.getCenter(find.byKey(const Key('slider-handle'))).dx - slider;
}

void main() {
  testWidgets('starts at the initial position', (tester) async {
    await pump(tester);
    expect(handleX(tester), closeTo(200, 0.5));
    // A fresh slider: the initial position is only read when it is created.
    await tester.pumpWidget(const SizedBox());
    await pump(tester, initial: 0.25);
    expect(handleX(tester), closeTo(100, 0.5));
  });

  testWidgets('dragging the handle moves it and clamps at the edges', (
    tester,
  ) async {
    await pump(tester);
    await tester.drag(
      find.byKey(const Key('slider-handle')),
      const Offset(100, 0),
    );
    await tester.pump();
    expect(handleX(tester), closeTo(300, 5));

    await tester.drag(
      find.byKey(const Key('slider-handle')),
      const Offset(500, 0),
    );
    await tester.pump();
    expect(handleX(tester), closeTo(400, 0.5));
  });

  testWidgets('tapping jumps the handle there', (tester) async {
    await pump(tester);
    final left = tester.getTopLeft(
      find.byKey(const Key('before-after-slider')),
    );
    await tester.tapAt(left + const Offset(80, 100));
    await tester.pump();
    expect(handleX(tester), closeTo(80, 0.5));
  });

  testWidgets('arrow keys nudge the handle', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key('before-after-slider')));
    await tester.pump();
    final before = handleX(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(handleX(tester), greaterThan(before));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(handleX(tester), lessThan(before));
  });

  testWidgets('exposes a slider to screen readers', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);
    expect(
      find.bySemanticsLabel('Before and after comparison'),
      findsOneWidget,
    );
    handle.dispose();
  });
}
