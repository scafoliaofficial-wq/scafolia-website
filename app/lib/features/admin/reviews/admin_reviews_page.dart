import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/state_views.dart';
import '../../reviews/review_repository.dart' show approvedReviewsProvider;
import '../../reviews/widgets/star_rating.dart';
import 'admin_review.dart';
import 'admin_reviews_repository.dart';
import '../../../core/touch_text_menu.dart';

/// `/admin/reviews`: the queue of reviews waiting for a decision.
/// Approve puts a review on the public site; Reject hides it; Delete removes it.
class AdminReviewsPage extends ConsumerStatefulWidget {
  const AdminReviewsPage({super.key});

  @override
  ConsumerState<AdminReviewsPage> createState() => _AdminReviewsPageState();
}

class _AdminReviewsPageState extends ConsumerState<AdminReviewsPage> {
  final _busy = <String>{}; // review ids with an action in flight
  ReviewStatus? _filter = ReviewStatus.pending; // null = all

  Future<void> _run(
    String id,
    Future<void> Function() action,
    String done,
  ) async {
    if (_busy.contains(id)) return;
    setState(() => _busy.add(id));
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } on ReviewModerationException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      // Reload either way: the review may have changed or vanished meanwhile.
      ref.invalidate(adminReviewsProvider);
      ref.invalidate(
        approvedReviewsProvider,
      ); // the public site shows approved ones
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Future<void> _delete(AdminReview r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this review?'),
        content: Text(
          'The review by ${r.clientName} will be removed for good.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('delete-confirm'),
            onPressed: () => Navigator.of(c).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(
      r.id,
      () => ref.read(adminReviewsRepositoryProvider).delete(r.id),
      'Review deleted.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final reviews = ref.watch(adminReviewsProvider);
    final theme = Theme.of(context);
    final date = DateFormat('d MMM y');
    final all = reviews.value;
    final shown = all
        ?.where((r) => _filter == null || r.status == _filter)
        .toList();

    return Material(
      type: MaterialType.transparency,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Reviews', style: theme.textTheme.headlineSmall),
                ),
                IconButton(
                  tooltip: 'Refresh',
                  icon: const Icon(Icons.refresh),
                  onPressed: () => ref.invalidate(adminReviewsProvider),
                ),
              ],
            ),
            if (all != null) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in ReviewStatus.values)
                    ChoiceChip(
                      key: Key('filter-${s.dbValue}'),
                      label: Text(
                        '${s.label} (${all.where((r) => r.status == s).length})',
                      ),
                      selected: _filter == s,
                      onSelected: (_) => setState(() => _filter = s),
                    ),
                  ChoiceChip(
                    key: const Key('filter-all'),
                    label: Text('All (${all.length})'),
                    selected: _filter == null,
                    onSelected: (_) => setState(() => _filter = null),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Expanded(
              child: reviews.when(
                loading: () => const LoadingView(),
                error: (_, _) => ErrorView(
                  message: 'Could not load reviews.',
                  onRetry: () => ref.invalidate(adminReviewsProvider),
                ),
                data: (_) => shown!.isEmpty
                    ? EmptyView(
                        message: all!.isEmpty
                            ? 'No reviews yet. New ones will show up here.'
                            : _filter == ReviewStatus.pending
                            ? 'No reviews are waiting.'
                            : 'No reviews match this filter.',
                      )
                    : ListView.separated(
                        itemCount: shown.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final r = shown[i];
                          final busy = _busy.contains(r.id);
                          final repo = ref.read(adminReviewsRepositoryProvider);
                          return Card(
                            key: Key('review-${r.id}'),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${r.clientName}, ${r.locationCity}',
                                          style: theme.textTheme.titleMedium,
                                        ),
                                      ),
                                      Chip(
                                        key: Key('status-${r.id}'),
                                        label: Text(r.status.label),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                    ],
                                  ),
                                  StarRating(rating: r.rating.toDouble()),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${r.serviceTag} · ${date.format(r.createdAt)}',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                  const SizedBox(height: 8),
                                  SelectableText(
                                    contextMenuBuilder: touchTextMenu,
                                    r.comment,
                                  ),
                                  const SizedBox(height: 12),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      if (r.status != ReviewStatus.approved)
                                        FilledButton(
                                          key: Key('approve-${r.id}'),
                                          onPressed: busy
                                              ? null
                                              : () => _run(
                                                  r.id,
                                                  () => repo.setStatus(
                                                    r.id,
                                                    ReviewStatus.approved,
                                                  ),
                                                  'Review approved and published.',
                                                ),
                                          child: const Text('Approve'),
                                        ),
                                      if (r.status != ReviewStatus.rejected)
                                        OutlinedButton(
                                          key: Key('reject-${r.id}'),
                                          onPressed: busy
                                              ? null
                                              : () => _run(
                                                  r.id,
                                                  () => repo.setStatus(
                                                    r.id,
                                                    ReviewStatus.rejected,
                                                  ),
                                                  'Review rejected.',
                                                ),
                                          child: const Text('Reject'),
                                        ),
                                      TextButton(
                                        key: Key('delete-${r.id}'),
                                        onPressed: busy
                                            ? null
                                            : () => _delete(r),
                                        child: const Text('Delete'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
