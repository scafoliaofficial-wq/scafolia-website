import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/shared/state_views.dart';
import 'package:material_ui/material_ui.dart';

Future<void> pump(WidgetTester tester, Widget child) =>
    tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));

void main() {
  testWidgets('LoadingView shows a spinner and optional message', (
    tester,
  ) async {
    await pump(tester, const LoadingView(message: 'Loading fish...'));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Loading fish...'), findsOneWidget);

    await pump(tester, const LoadingView());
    expect(find.byType(Text), findsNothing);
  });

  testWidgets('ErrorView shows the message and retry calls back', (
    tester,
  ) async {
    var retries = 0;
    await pump(
      tester,
      ErrorView(message: 'Could not load', onRetry: () => retries++),
    );
    expect(find.text('Could not load'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    expect(retries, 1);
  });

  testWidgets('ErrorView without onRetry has no button', (tester) async {
    await pump(tester, const ErrorView());
    expect(
      find.text('Something went wrong. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('EmptyView shows message and optional action', (tester) async {
    await pump(tester, const EmptyView(message: 'No items match'));
    expect(find.text('No items match'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);

    var cleared = false;
    await pump(
      tester,
      EmptyView(
        message: 'No items match',
        action: TextButton(
          onPressed: () => cleared = true,
          child: const Text('Clear filters'),
        ),
      ),
    );
    await tester.tap(find.text('Clear filters'));
    expect(cleared, isTrue);
  });
}
