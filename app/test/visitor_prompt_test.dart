import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/core/router.dart';
import 'package:goldfish_aquarium/features/leads/callback_sheet.dart';
import 'package:goldfish_aquarium/features/leads/inquiry_repository.dart';
import 'package:goldfish_aquarium/features/leads/visitor_memory.dart';
import 'package:goldfish_aquarium/features/leads/visitor_prompt.dart';
import 'package:goldfish_aquarium/main.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

Future<(ProviderContainer, List<Map<String, dynamic>>)> pumpSite(
  WidgetTester tester,
  VisitorMemory memory,
) async {
  final rows = <Map<String, dynamic>>[];
  tester.view.physicalSize = const Size(500, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...fakeBackendOverrides(),
        visitorMemoryProvider.overrideWithValue(memory),
        inquiryRepositoryProvider.overrideWithValue(
          InquiryRepository((row) async => rows.add(row)),
        ),
      ],
      child: const GoldfishApp(),
    ),
  );
  await tester.pumpAndSettle();
  final c = ProviderScope.containerOf(tester.element(find.byType(GoldfishApp)));
  return (c, rows);
}

Future<void> wait(WidgetTester tester, Duration d) async {
  await tester.pump(d);
  await tester.pumpAndSettle();
}

void main() {
  group('VisitorMemory', () {
    var now = DateTime(2026);
    String? saved;
    VisitorMemory memory() => VisitorMemory(
      read: () => saved,
      write: (v) => saved = v,
      now: () => now,
    );
    setUp(() {
      now = DateTime(2026);
      saved = null;
    });

    test('asks a new visitor, then leaves them alone for the pause', () {
      expect(memory().mayAsk(visitorPromptPause), isTrue);
      memory().markShown();
      expect(memory().mayAsk(visitorPromptPause), isFalse);
      now = now.add(visitorPromptPause);
      expect(memory().mayAsk(visitorPromptPause), isTrue);
    });
    test('never asks again once details were sent', () {
      memory().markSent();
      now = now.add(const Duration(days: 999));
      expect(memory().mayAsk(visitorPromptPause), isFalse);
    });
    test('still remembers when the browser stores nothing', () {
      final m = VisitorMemory(read: () => null, write: (_) {});
      m.markShown();
      expect(m.mayAsk(visitorPromptPause), isFalse);
    });
  });

  testWidgets('opens after the delay and saves a visitor lead', (tester) async {
    final (_, rows) = await pumpSite(tester, VisitorMemory());
    await wait(tester, visitorPromptDelay ~/ 2);
    expect(find.byType(CallbackSheet), findsNothing);
    await wait(tester, visitorPromptDelay);
    expect(find.text('Planning an aquarium?'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'Name'), 'Ravi');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'WhatsApp number'),
      '9876543210',
    );
    await tester.tap(find.text('Send my details'));
    await tester.pumpAndSettle();
    expect(rows.single['source'], 'visitor');
    expect(find.byKey(const Key('callback-success')), findsOneWidget);
  });

  testWidgets('closing it keeps it closed', (tester) async {
    await pumpSite(tester, VisitorMemory());
    await wait(tester, visitorPromptDelay * 1.1);
    await tester.tap(find.byKey(const Key('visitor-skip')));
    await tester.pumpAndSettle();
    await wait(tester, visitorPromptDelay * 2);
    expect(find.byType(CallbackSheet), findsNothing);
  });

  testWidgets('waits on the contact page and behind an open menu', (
    tester,
  ) async {
    final (c, _) = await pumpSite(tester, VisitorMemory());
    c.read(routerProvider).go('/contact');
    await tester.pumpAndSettle();
    await wait(tester, visitorPromptDelay * 1.5);
    expect(find.byType(CallbackSheet), findsNothing);

    c.read(routerProvider).go('/about');
    await tester.pumpAndSettle();
    await tester.tap(find.text('MENU'));
    await tester.pumpAndSettle();
    await wait(tester, const Duration(seconds: 20));
    expect(find.byType(CallbackSheet), findsNothing);

    await tester.tap(find.text('CLOSE'));
    await tester.pumpAndSettle();
    await wait(tester, const Duration(seconds: 6));
    expect(find.byType(CallbackSheet), findsOneWidget);
  });
}
