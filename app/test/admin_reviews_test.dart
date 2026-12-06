import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/admin/reviews/admin_review.dart';
import 'package:goldfish_aquarium/features/admin/reviews/admin_reviews_page.dart';
import 'package:goldfish_aquarium/features/admin/reviews/admin_reviews_repository.dart';
import 'package:material_ui/material_ui.dart';

Map<String, dynamic> rv(
  String id,
  String status, {
  String name = 'Asha',
  String at = '2026-03-04T10:00:00Z',
}) => {
  'id': id,
  'client_name': name,
  'location_city': 'Pune',
  'service_tag': 'Custom Aquarium Build',
  'rating': 5,
  'comment': 'Lovely work $id',
  'status': status,
  'created_at': at,
};

class Fake {
  Fake(this.rows);
  List<Map<String, dynamic>> rows;
  final calls = <String>[];
  int affected = 1;
  bool fail = false;
  bool failLoad = false;

  AdminReviewsRepository get repo => AdminReviewsRepository(
    (_) async {
      if (failLoad) throw Exception('x');
      return rows;
    },
    updateStatus: (id, status) async {
      if (fail) throw Exception('x');
      calls.add('$status:$id');
      if (affected > 0) {
        rows = [
          for (final r in rows) r['id'] == id ? {...r, 'status': status} : r,
        ];
      }
      return affected;
    },
    deleteRow: (id) async {
      if (fail) throw Exception('x');
      calls.add('delete:$id');
      if (affected > 0) {
        rows = [
          for (final r in rows)
            if (r['id'] != id) r,
        ];
      }
      return affected;
    },
  );
}

Future<void> pump(WidgetTester tester, Fake f) async {
  await tester.binding.setSurfaceSize(const Size(1000, 1400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [adminReviewsRepositoryProvider.overrideWithValue(f.repo)],
      child: const MaterialApp(home: Scaffold(body: AdminReviewsPage())),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('unknown status falls back to pending', () {
    expect(AdminReview.fromJson(rv('a', 'weird')).status, ReviewStatus.pending);
  });

  group('repository', () {
    test('zero affected rows is an error, not silent success', () {
      final r = AdminReviewsRepository(
        (_) async => [],
        updateStatus: (_, _) async => 0,
        deleteRow: (_) async => 0,
      );
      expect(
        () => r.setStatus('a', ReviewStatus.approved),
        throwsA(isA<ReviewModerationException>()),
      );
      expect(() => r.delete('a'), throwsA(isA<ReviewModerationException>()));
    });
    test('network errors are mapped', () {
      final r = AdminReviewsRepository(
        (_) async => [],
        updateStatus: (_, _) async => throw Exception('x'),
        deleteRow: (_) async => throw Exception('x'),
      );
      expect(
        () => r.setStatus('a', ReviewStatus.approved),
        throwsA(
          predicate(
            (e) =>
                e is ReviewModerationException &&
                e.message.contains('connection'),
          ),
        ),
      );
    });
  });

  testWidgets('shows only pending reviews, with the count', (tester) async {
    await pump(
      tester,
      Fake([
        rv('a', 'pending'),
        rv('b', 'approved'),
        rv('c', 'rejected'),
        rv('d', 'pending'),
      ]),
    );
    expect(find.text('Pending (2)'), findsOneWidget);
    expect(find.byKey(const Key('review-a')), findsOneWidget);
    expect(find.byKey(const Key('review-d')), findsOneWidget);
    expect(find.byKey(const Key('review-b')), findsNothing);
    expect(find.text('Lovely work a'), findsOneWidget);
  });

  testWidgets('empty queue message', (tester) async {
    await pump(tester, Fake([rv('b', 'approved')]));
    expect(find.text('No reviews are waiting.'), findsOneWidget);
  });

  testWidgets('approve removes it from the queue', (tester) async {
    final f = Fake([rv('a', 'pending'), rv('d', 'pending')]);
    await pump(tester, f);
    await tester.tap(find.byKey(const Key('approve-a')));
    await tester.pumpAndSettle();
    expect(f.calls, ['approved:a']);
    expect(find.byKey(const Key('review-a')), findsNothing);
    expect(find.text('Pending (1)'), findsOneWidget);
    expect(find.text('Approved (1)'), findsOneWidget);
    expect(find.text('Review approved and published.'), findsOneWidget);
  });

  testWidgets('reject removes it from the queue', (tester) async {
    final f = Fake([rv('a', 'pending')]);
    await pump(tester, f);
    await tester.tap(find.byKey(const Key('reject-a')));
    await tester.pumpAndSettle();
    expect(f.calls, ['rejected:a']);
    expect(find.byKey(const Key('review-a')), findsNothing);
  });

  testWidgets('delete asks first; cancel keeps the review', (tester) async {
    final f = Fake([rv('a', 'pending')]);
    await pump(tester, f);
    await tester.tap(find.byKey(const Key('delete-a')));
    await tester.pumpAndSettle();
    expect(find.text('Delete this review?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(f.calls, isEmpty);
    expect(find.byKey(const Key('review-a')), findsOneWidget);
  });

  testWidgets('delete confirmed removes the review', (tester) async {
    final f = Fake([rv('a', 'pending')]);
    await pump(tester, f);
    await tester.tap(find.byKey(const Key('delete-a')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-confirm')));
    await tester.pumpAndSettle();
    expect(f.calls, ['delete:a']);
    expect(find.byKey(const Key('review-a')), findsNothing);
  });

  testWidgets('a failure is reported and the review stays', (tester) async {
    final f = Fake([rv('a', 'pending')])..fail = true;
    await pump(tester, f);
    await tester.tap(find.byKey(const Key('approve-a')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not update the review'), findsOneWidget);
    expect(find.byKey(const Key('review-a')), findsOneWidget);
  });

  testWidgets(
    'a review that vanished meanwhile is reported, not faked as done',
    (tester) async {
      final f = Fake([rv('a', 'pending')])..affected = 0;
      await pump(tester, f);
      await tester.tap(find.byKey(const Key('approve-a')));
      await tester.pumpAndSettle();
      expect(find.textContaining('no longer exists'), findsOneWidget);
    },
  );

  testWidgets('a load failure offers retry', (tester) async {
    final f = Fake([rv('a', 'pending')])..failLoad = true;
    await pump(tester, f);
    expect(find.text('Could not load reviews.'), findsOneWidget);
    f.failLoad = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('review-a')), findsOneWidget);
  });

  group('filters', () {
    final data = [
      rv('a', 'pending'),
      rv('b', 'approved'),
      rv('c', 'rejected'),
      rv('d', 'approved'),
    ];

    testWidgets('chips show a count per status and for all', (tester) async {
      await pump(tester, Fake(data));
      expect(find.text('Pending (1)'), findsOneWidget);
      expect(find.text('Approved (2)'), findsOneWidget);
      expect(find.text('Rejected (1)'), findsOneWidget);
      expect(find.text('All (4)'), findsOneWidget);
    });

    testWidgets('each chip filters the list', (tester) async {
      await pump(tester, Fake(data));
      await tester.tap(find.byKey(const Key('filter-approved')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('review-b')), findsOneWidget);
      expect(find.byKey(const Key('review-d')), findsOneWidget);
      expect(find.byKey(const Key('review-a')), findsNothing);
      await tester.tap(find.byKey(const Key('filter-all')));
      await tester.pumpAndSettle();
      expect(find.byType(Card), findsNWidgets(4));
    });

    testWidgets(
      'actions fit the status: no approve on approved, no reject on rejected',
      (tester) async {
        await pump(tester, Fake(data));
        await tester.tap(find.byKey(const Key('filter-all')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('approve-b')), findsNothing);
        expect(find.byKey(const Key('reject-b')), findsOneWidget);
        expect(find.byKey(const Key('approve-c')), findsOneWidget);
        expect(find.byKey(const Key('reject-c')), findsNothing);
        expect(find.byKey(const Key('delete-c')), findsOneWidget);
      },
    );

    testWidgets('an approved review can be rejected, and counts follow', (
      tester,
    ) async {
      final f = Fake(data);
      await pump(tester, f);
      await tester.tap(find.byKey(const Key('filter-approved')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('reject-b')));
      await tester.pumpAndSettle();
      expect(f.calls, ['rejected:b']);
      expect(find.text('Approved (1)'), findsOneWidget);
      expect(find.text('Rejected (2)'), findsOneWidget);
      expect(find.byKey(const Key('review-b')), findsNothing);
    });

    testWidgets('an empty filter says so', (tester) async {
      await pump(tester, Fake(data));
      await tester.tap(find.byKey(const Key('filter-pending')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('approve-a')));
      await tester.pumpAndSettle();
      expect(find.text('No reviews are waiting.'), findsOneWidget);
    });
  });
}
