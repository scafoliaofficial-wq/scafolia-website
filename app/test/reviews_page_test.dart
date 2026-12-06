import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/reviews/review_repository.dart';
import 'package:goldfish_aquarium/features/reviews/reviews_page.dart';
import 'package:material_ui/material_ui.dart';

Map<String, dynamic> row(String id, String name, int rating) => {
  'id': id,
  'client_name': name,
  'location_city': 'Pune',
  'service_tag': 'AMC',
  'rating': rating,
  'comment': 'Comment from $name',
  'created_at': '2026-01-02T03:04:05Z',
};

Future<void> pump(WidgetTester tester, ReviewRowsFetch fetch) async {
  await tester.binding.setSurfaceSize(const Size(1000, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        reviewRepositoryProvider.overrideWithValue(
          ReviewRepository(fetchApproved: fetch, insert: (_) async {}),
        ),
      ],
      child: const MaterialApp(home: Scaffold(body: ReviewsPage())),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows average, count and a card per review', (tester) async {
    await pump(tester, () async => [row('a', 'Asha', 5), row('b', 'Ravi', 4)]);
    expect(find.text('4.5'), findsOneWidget);
    expect(find.text('2 reviews'), findsOneWidget);
    expect(find.text('Comment from Asha'), findsOneWidget);
    expect(find.text('Comment from Ravi'), findsOneWidget);
    expect(find.byType(ReviewCard), findsNWidgets(2));
  });

  testWidgets('empty state', (tester) async {
    await pump(tester, () async => []);
    expect(find.textContaining('No reviews yet'), findsOneWidget);
    expect(find.byKey(const Key('reviews-summary')), findsNothing);
  });

  testWidgets('error state offers retry and recovers', (tester) async {
    var fail = true;
    await pump(tester, () async {
      if (fail) throw Exception('offline');
      return [row('a', 'Asha', 5)];
    });
    expect(find.text('Could not load reviews.'), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Comment from Asha'), findsOneWidget);
  });
}
