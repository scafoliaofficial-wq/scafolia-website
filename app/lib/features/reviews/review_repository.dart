import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase_client.dart';
import '../leads/inquiry_models.dart' show TooManyRequestsException;
import 'review_models.dart';

const int maxReviewName = 100;
const int maxReviewComment = 2000;

typedef ReviewRowsFetch = Future<List<Map<String, dynamic>>> Function();
typedef ReviewInsert = Future<void> Function(Map<String, dynamic> row);

/// Reads approved reviews and saves new ones as "pending" for moderation.
class ReviewRepository {
  ReviewRepository({required this.fetchApproved, required this.insert});

  final ReviewRowsFetch fetchApproved;
  final ReviewInsert insert;

  /// Approved reviews, newest first.
  Future<List<Review>> approved() async {
    final rows = await fetchApproved();
    return rows.map(Review.fromJson).toList();
  }

  /// Saves [review] as pending. Invalid input throws [ArgumentError] (the form
  /// validates first); the hourly database limit throws [TooManyRequestsException].
  Future<void> submit(ReviewSubmission review) async {
    final name = review.clientName.trim();
    final city = review.locationCity.trim();
    final tag = review.serviceTag.trim();
    final comment = review.comment.trim();
    if (name.isEmpty || name.length > maxReviewName) {
      throw ArgumentError.value(review.clientName, 'clientName');
    }
    if (city.isEmpty) {
      throw ArgumentError.value(review.locationCity, 'locationCity');
    }
    if (tag.isEmpty) throw ArgumentError.value(review.serviceTag, 'serviceTag');
    if (review.rating < 1 || review.rating > 5) {
      throw ArgumentError.value(review.rating, 'rating', 'must be 1 to 5');
    }
    if (comment.isEmpty || comment.length > maxReviewComment) {
      throw ArgumentError.value(comment.length, 'comment');
    }

    try {
      await insert({
        'client_name': name,
        'location_city': city,
        'service_tag': tag,
        'rating': review.rating,
        'comment': comment,
        // The database forces status to 'pending' for visitors anyway.
        'status': 'pending',
      });
    } catch (e) {
      if (e.toString().contains('Too many')) {
        throw const TooManyRequestsException();
      }
      rethrow;
    }
  }
}

final reviewRepositoryProvider = Provider<ReviewRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return ReviewRepository(
    fetchApproved: () async {
      final rows = await client
          .from('reviews')
          .select()
          .eq('status', 'approved')
          .order('created_at', ascending: false);
      return List<Map<String, dynamic>>.from(rows);
    },
    // No .select(): visitors may insert reviews but cannot read pending ones back.
    insert: (row) async {
      await client.from('reviews').insert(row);
    },
  );
});

final approvedReviewsProvider = FutureProvider<List<Review>>(
  (ref) => ref.watch(reviewRepositoryProvider).approved(),
);
