import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/leads/inquiry_models.dart';
import 'package:goldfish_aquarium/features/reviews/review_models.dart';
import 'package:goldfish_aquarium/features/reviews/review_repository.dart';

Map<String, dynamic> row(String id, int rating) => {
  'id': id,
  'client_name': 'Asha',
  'location_city': 'Pune',
  'service_tag': 'AMC',
  'rating': rating,
  'comment': 'Great',
  'created_at': '2026-01-02T03:04:05Z',
};

const good = ReviewSubmission(
  clientName: ' Asha ',
  locationCity: 'Pune',
  serviceTag: 'AMC',
  rating: 5,
  comment: ' Great work ',
);

void main() {
  test('approved() maps rows to Review objects', () async {
    final repo = ReviewRepository(
      fetchApproved: () async => [row('a', 5), row('b', 4)],
      insert: (_) async {},
    );
    final list = await repo.approved();
    expect(list.map((r) => r.id), ['a', 'b']);
    expect(list.first.clientName, 'Asha');
    expect(list.first.createdAt.year, 2026);
  });

  test('averageRating', () {
    expect(averageRating(const []), isNull);
    final r = [row('a', 5), row('b', 4)].map(Review.fromJson).toList();
    expect(averageRating(r), 4.5);
  });

  test('submit trims, sends pending row', () async {
    Map<String, dynamic>? sent;
    final repo = ReviewRepository(
      fetchApproved: () async => [],
      insert: (r) async => sent = r,
    );
    await repo.submit(good);
    expect(sent!['client_name'], 'Asha');
    expect(sent!['comment'], 'Great work');
    expect(sent!['status'], 'pending');
    expect(sent!['rating'], 5);
  });

  test('invalid input throws ArgumentError and saves nothing', () async {
    var calls = 0;
    final repo = ReviewRepository(
      fetchApproved: () async => [],
      insert: (_) async => calls++,
    );
    ReviewSubmission with_({
      int rating = 5,
      String comment = 'ok',
      String name = 'A',
    }) => ReviewSubmission(
      clientName: name,
      locationCity: 'Pune',
      serviceTag: 'AMC',
      rating: rating,
      comment: comment,
    );
    for (final bad in [
      with_(rating: 0),
      with_(rating: 6),
      with_(comment: '  '),
      with_(comment: 'x' * 2001),
      with_(name: ''),
      with_(name: 'n' * 101),
    ]) {
      expect(() => repo.submit(bad), throwsArgumentError);
    }
    expect(calls, 0);
  });

  test('database rate limit becomes TooManyRequestsException', () async {
    final repo = ReviewRepository(
      fetchApproved: () async => [],
      insert: (_) async =>
          throw Exception('Too many reviews, please try later'),
    );
    expect(() => repo.submit(good), throwsA(isA<TooManyRequestsException>()));
  });

  test('other errors are rethrown', () async {
    final repo = ReviewRepository(
      fetchApproved: () async => [],
      insert: (_) async => throw Exception('offline'),
    );
    expect(() => repo.submit(good), throwsA(isA<Exception>()));
  });
}
