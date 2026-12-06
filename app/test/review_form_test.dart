import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/reviews/review_form.dart';
import 'package:goldfish_aquarium/features/reviews/review_repository.dart';
import 'package:material_ui/material_ui.dart';

Future<List<Map<String, dynamic>>> openForm(
  WidgetTester tester, {
  Object? failWith,
}) async {
  final rows = <Map<String, dynamic>>[];
  await tester.binding.setSurfaceSize(const Size(800, 1400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        reviewRepositoryProvider.overrideWithValue(
          ReviewRepository(
            fetchApproved: () async => [],
            insert: (row) async {
              if (failWith != null) throw failWith;
              rows.add(row);
            },
          ),
        ),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showReviewForm(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return rows;
}

Future<void> fillText(WidgetTester tester) async {
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Your name'),
    'Asha',
  );
  await tester.enterText(find.widgetWithText(TextFormField, 'City'), 'Pune');
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Your review'),
    'Lovely tank',
  );
}

void main() {
  testWidgets('empty form shows errors, including missing rating', (
    tester,
  ) async {
    final rows = await openForm(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Submit review'));
    await tester.pump();
    expect(find.text('Please choose a rating'), findsOneWidget);
    expect(find.text('Please enter your name'), findsOneWidget);
    expect(find.text('Please enter your city'), findsOneWidget);
    expect(rows, isEmpty);
  });

  testWidgets('text filled but no rating still blocks submit', (tester) async {
    final rows = await openForm(tester);
    await fillText(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Submit review'));
    await tester.pump();
    expect(find.text('Please choose a rating'), findsOneWidget);
    expect(rows, isEmpty);
  });

  testWidgets('valid review is saved as pending and shows confirmation', (
    tester,
  ) async {
    final rows = await openForm(tester);
    await tester.tap(find.byKey(const Key('star-4')));
    await tester.pump();
    await fillText(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Submit review'));
    await tester.pumpAndSettle();
    expect(rows.single['rating'], 4);
    expect(rows.single['status'], 'pending');
    expect(rows.single['client_name'], 'Asha');
    expect(find.byKey(const Key('review-success')), findsOneWidget);
    expect(find.textContaining('pending approval'), findsOneWidget);
  });

  testWidgets('rate limit shows a message and keeps the form', (tester) async {
    await openForm(
      tester,
      failWith: Exception('Too many reviews, please try later'),
    );
    await tester.tap(find.byKey(const Key('star-5')));
    await tester.pump();
    await fillText(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Submit review'));
    await tester.pumpAndSettle();
    expect(find.textContaining('several requests'), findsOneWidget);
    expect(find.byKey(const Key('review-success')), findsNothing);
  });
}
