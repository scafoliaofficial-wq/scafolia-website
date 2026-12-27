import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../review_models.dart';
import '../reviews_page.dart' show ReviewCard;
import '../../../core/text/site_text.dart';

/// Swipeable row of review cards with arrows and dots. No auto-advance, so it
/// never moves under someone who is reading.
class ReviewCarousel extends StatefulWidget {
  const ReviewCarousel({
    super.key,
    required this.reviews,
    this.viewportFraction = 0.9,
  });

  final List<Review> reviews;
  final double viewportFraction;

  @override
  State<ReviewCarousel> createState() => _ReviewCarouselState();
}

class _ReviewCarouselState extends State<ReviewCarousel> {
  late PageController _controller;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _controller = PageController(viewportFraction: widget.viewportFraction);
  }

  @override
  void didUpdateWidget(ReviewCarousel old) {
    super.didUpdateWidget(old);
    if (old.viewportFraction != widget.viewportFraction) {
      _controller.dispose();
      _controller = PageController(
        viewportFraction: widget.viewportFraction,
        initialPage: _page,
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _go(int page) => _controller.animateToPage(
    page,
    duration: const Duration(milliseconds: 250),
    curve: Curves.easeOut,
  );

  @override
  Widget build(BuildContext context) {
    final n = widget.reviews.length;
    final scheme = Theme.of(context).colorScheme;
    // Arrow keys move between reviews while the arrow buttons (or anything
    // else inside) has focus. The Focus itself is not a tab stop.
    return Semantics(
      container: true,
      label: tx('a11y.reviews'),
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: (node, event) {
          if (event is KeyUpEvent || n < 2) return KeyEventResult.ignored;
          if (event.logicalKey == LogicalKeyboardKey.arrowLeft && _page > 0) {
            _go(_page - 1);
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.arrowRight &&
              _page < _lastPage) {
            _go(_page + 1);
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: _body(context, n, scheme),
      ),
    );
  }

  /// The furthest page the row can scroll to: several cards may show at once.
  int get _lastPage => (widget.reviews.length - 1 / widget.viewportFraction)
      .round()
      .clamp(0, widget.reviews.length);

  Widget _body(BuildContext context, int n, ColorScheme scheme) {
    final last = _lastPage;
    return Column(
      children: [
        SizedBox(
          height: 250,
          child: PageView.builder(
            key: const Key('review-carousel'),
            controller: _controller,
            // The first card starts at the left edge, in line with the page.
            padEnds: false,
            itemCount: n,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (context, i) => Semantics(
              container: true,
              label: tx('a11y.review_position', {'number': i + 1, 'total': n}),
              child: Padding(
                padding: const EdgeInsets.only(right: 16),
                child: ReviewCard(widget.reviews[i], maxLines: 4),
              ),
            ),
          ),
        ),
        if (last > 0) ...[
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: tx('a11y.previous_review'),
                icon: const Icon(Icons.chevron_left),
                onPressed: _page > 0 ? () => _go(_page - 1) : null,
              ),
              // The dots only repeat what "Review x of n" already says.
              for (var i = 0; i <= last; i++)
                ExcludeSemantics(
                  child: Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i == _page
                          ? scheme.primary
                          : scheme.outlineVariant,
                    ),
                  ),
                ),
              IconButton(
                tooltip: tx('a11y.next_review'),
                icon: const Icon(Icons.chevron_right),
                onPressed: _page < last ? () => _go(_page + 1) : null,
              ),
            ],
          ),
        ],
      ],
    );
  }
}
