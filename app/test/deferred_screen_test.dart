import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/core/deferred_screen.dart';
import 'package:material_ui/material_ui.dart';

Widget host(Widget child) => MaterialApp(home: child);

void main() {
  group('DeferredLibrary', () {
    test('loads once however many callers ask', () async {
      var calls = 0;
      final lib = DeferredLibrary(() async => calls++);
      await Future.wait([lib.ensureLoaded(), lib.ensureLoaded()]);
      await lib.ensureLoaded();
      expect(calls, 1);
      expect(lib.isLoaded, isTrue);
    });

    test('a failed load can be retried and then succeeds', () async {
      var calls = 0;
      final lib = DeferredLibrary(() async {
        calls++;
        if (calls == 1) throw Exception('offline');
      });
      await expectLater(lib.ensureLoaded(), throwsException);
      expect(lib.isLoaded, isFalse);
      await lib.ensureLoaded();
      expect(lib.isLoaded, isTrue);
      expect(calls, 2);
    });
  });

  group('DeferredScreen', () {
    testWidgets('shows a spinner while loading, then the page', (tester) async {
      final gate = Completer<void>();
      final lib = DeferredLibrary(() => gate.future);
      var built = 0;
      await tester.pumpWidget(
        host(
          DeferredScreen(
            library: lib,
            builder: () {
              built++;
              return const Text('admin page');
            },
          ),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('admin page'), findsNothing);
      expect(
        built,
        0,
        reason: 'page code must not run before the library is loaded',
      );
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('admin page'), findsOneWidget);
    });

    testWidgets('an already loaded library builds straight away', (
      tester,
    ) async {
      final lib = DeferredLibrary(() async {});
      await lib.ensureLoaded();
      await tester.pumpWidget(
        host(DeferredScreen(library: lib, builder: () => const Text('now'))),
      );
      expect(find.text('now'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('a failed download offers Retry, and Retry works', (
      tester,
    ) async {
      var calls = 0;
      final lib = DeferredLibrary(() async {
        calls++;
        if (calls == 1) throw Exception('offline');
      });
      await tester.pumpWidget(
        host(DeferredScreen(library: lib, builder: () => const Text('page'))),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Could not load this page'), findsOneWidget);
      expect(find.text('page'), findsNothing);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('page'), findsOneWidget);
    });
  });
}
