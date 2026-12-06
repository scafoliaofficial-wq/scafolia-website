import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase_client.dart';
import 'admin_review.dart';

class ReviewModerationException implements Exception {
  const ReviewModerationException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Admin access to `reviews` (row-level security lets only admins see
/// pending and rejected ones, and change or delete any).
class AdminReviewsRepository {
  AdminReviewsRepository(this.fetch, {this.updateStatus, this.deleteRow});

  final Future<List<Map<String, dynamic>>> Function(int limit) fetch;

  /// Returns how many rows were changed (0 when the review is gone or the
  /// caller is not allowed; the database does not raise an error for that).
  final Future<int> Function(String id, String status)? updateStatus;
  final Future<int> Function(String id)? deleteRow;

  /// Newest first, at most [limit].
  Future<List<AdminReview>> reviews({int limit = 500}) async =>
      (await fetch(limit)).map(AdminReview.fromJson).toList();

  Future<void> setStatus(String id, ReviewStatus to) async {
    final int n;
    try {
      n = await updateStatus!(id, to.dbValue);
    } catch (_) {
      throw const ReviewModerationException(
        'Could not update the review. Check your connection and try again.',
      );
    }
    if (n == 0) {
      throw const ReviewModerationException(
        'This review no longer exists or you are not allowed to change it.',
      );
    }
  }

  Future<void> delete(String id) async {
    final int n;
    try {
      n = await deleteRow!(id);
    } catch (_) {
      throw const ReviewModerationException(
        'Could not delete the review. Check your connection and try again.',
      );
    }
    if (n == 0) {
      throw const ReviewModerationException(
        'This review no longer exists or you are not allowed to delete it.',
      );
    }
  }
}

final adminReviewsRepositoryProvider = Provider<AdminReviewsRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return AdminReviewsRepository(
    (limit) async {
      final rows = await client
          .from('reviews')
          .select()
          .order('created_at', ascending: false)
          .limit(limit);
      return List<Map<String, dynamic>>.from(rows);
    },
    updateStatus: (id, status) async {
      final rows = await client
          .from('reviews')
          .update({'status': status})
          .eq('id', id)
          .select('id');
      return (rows as List).length;
    },
    deleteRow: (id) async {
      final rows = await client
          .from('reviews')
          .delete()
          .eq('id', id)
          .select('id');
      return (rows as List).length;
    },
  );
});

final adminReviewsProvider = FutureProvider<List<AdminReview>>(
  (ref) => ref.watch(adminReviewsRepositoryProvider).reviews(),
);
