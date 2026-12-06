import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/responsive.dart';
import '../../shared/state_views.dart';
import 'review_models.dart';
import 'review_form.dart';
import 'review_repository.dart';
import 'widgets/star_rating.dart';
import '../../shared/sample_label.dart';

/// Public reviews page: average rating on top, then one card per approved review.
class ReviewsPage extends ConsumerWidget {
  const ReviewsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviews = ref.watch(approvedReviewsProvider);
    return Material(
      type: MaterialType.transparency,
      child: reviews.when(
        loading: () => const LoadingView(message: 'Loading reviews'),
        error: (_, _) => ErrorView(
          message: 'Could not load reviews.',
          onRetry: () => ref.invalidate(approvedReviewsProvider),
        ),
        data: (list) => list.isEmpty
            ? EmptyView(
                message:
                    'No reviews yet. Be the first to share your experience!',
                icon: Icons.star_outline,
                action: FilledButton(
                  onPressed: () => showReviewForm(context),
                  child: const Text('Write a review'),
                ),
              )
            : _ReviewList(list),
      ),
    );
  }
}

class _ReviewList extends StatelessWidget {
  const _ReviewList(this.reviews);
  final List<Review> reviews;

  @override
  Widget build(BuildContext context) {
    final columns = context.responsive(mobile: 1, tablet: 2, desktop: 3);
    return SingleChildScrollView(
      child: ResponsiveContainer(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Customer reviews',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                  FilledButton(
                    onPressed: () => showReviewForm(context),
                    child: const Text('Write a review'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _Summary(reviews),
              const SizedBox(height: 20),
              LayoutBuilder(
                builder: (context, c) {
                  const gap = 16.0;
                  final width = (c.maxWidth - gap * (columns - 1)) / columns;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final r in reviews)
                        SizedBox(width: width, child: ReviewCard(r)),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary(this.reviews);
  final List<Review> reviews;

  @override
  Widget build(BuildContext context) {
    // Sample reviews never count towards the score.
    final real = reviews.where((r) => !r.isSample).toList();
    if (real.isEmpty) {
      return Text(
        'No verified reviews yet. The reviews below are sample entries that '
        'show how this page will look.',
        key: const Key('reviews-summary'),
        style: Theme.of(context).textTheme.bodyMedium,
      );
    }
    final avg = averageRating(real)!;
    final count = real.length;
    return Row(
      key: const Key('reviews-summary'),
      children: [
        Text(
          avg.toStringAsFixed(1),
          style: Theme.of(context).textTheme.displaySmall,
        ),
        const SizedBox(width: 12),
        StarRating(rating: avg, size: 24),
        const SizedBox(width: 12),
        Text('$count review${count == 1 ? '' : 's'}'),
      ],
    );
  }
}

class ReviewCard extends StatelessWidget {
  const ReviewCard(this.review, {super.key});
  final Review review;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                StarRating(rating: review.rating.toDouble()),
                const Spacer(),
                if (review.isSample) const SampleLabel(text: 'Sample review'),
              ],
            ),
            const SizedBox(height: 8),
            Text(review.comment),
            const SizedBox(height: 12),
            Text(review.clientName, style: theme.textTheme.titleSmall),
            Text(
              '${review.locationCity} · ${review.serviceTag} · '
              '${DateFormat.yMMM().format(review.createdAt)}',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
