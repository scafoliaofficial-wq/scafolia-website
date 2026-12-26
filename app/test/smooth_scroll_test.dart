import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/shared/motion.dart';
import 'package:goldfish_aquarium/shared/smooth_scroll.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late ScrollController scroll;

  Future<void> pump(WidgetTester tester, {bool reduced = false}) =>
      tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(800, 600),
              disableAnimations: reduced,
            ),
            child: SmoothScroll(
              builder: (context, controller) {
                scroll = controller;
                return SingleChildScrollView(
                  controller: controller,
                  child: const Column(
                    children: [
                      SizedBox(
                        height: 300,
                        child: OnScreen(
                          offScreen: Text('still'),
                          child: Text('video'),
                        ),
                      ),
                      SizedBox(height: 3000),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      );

  Future<void> wheel(
    WidgetTester tester,
    double dy, [
    PointerDeviceKind kind = PointerDeviceKind.mouse,
  ]) => tester.sendEventToBinding(
    PointerScrollEvent(
      position: const Offset(400, 300),
      scrollDelta: Offset(0, dy),
      kind: kind,
    ),
  );

  testWidgets('wheel steps glide, and quick steps add up', (tester) async {
    await pump(tester);
    await wheel(tester, 100);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(scroll.offset, inExclusiveRange(0, 100));
    await wheel(tester, 100);
    await tester.pumpAndSettle();
    expect(scroll.offset, 200);
  });

  testWidgets('stops at the ends', (tester) async {
    await pump(tester);
    await wheel(tester, 99999);
    await tester.pumpAndSettle();
    expect(scroll.offset, scroll.position.maxScrollExtent);
  });

  testWidgets('trackpad and reduced motion move at once', (tester) async {
    await pump(tester);
    await wheel(tester, 100, PointerDeviceKind.trackpad);
    expect(scroll.offset, 100);
    await pump(tester, reduced: true);
    await wheel(tester, 100);
    expect(scroll.offset, 200);
  });

  testWidgets('OnScreen swaps its child out while scrolled away', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('video'), findsOneWidget);
    scroll.jumpTo(1000);
    await tester.pumpAndSettle();
    expect(find.text('still'), findsOneWidget);
    expect(find.text('video'), findsNothing);
    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    expect(find.text('video'), findsOneWidget);
  });
}
