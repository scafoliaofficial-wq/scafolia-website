import 'package:material_ui/material_ui.dart';

/// Read-only star row. [rating] may be fractional (4.5 shows a half star).
class StarRating extends StatelessWidget {
  const StarRating({
    super.key,
    required this.rating,
    this.size = 18,
    this.color,
  });

  final double rating;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.tertiary;
    final r = rating.clamp(0, 5).toDouble();
    return Semantics(
      label: 'Rated ${_fmt(r)} out of 5',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 1; i <= 5; i++)
              Icon(
                r >= i
                    ? Icons.star
                    : (r >= i - 0.5 ? Icons.star_half : Icons.star_border),
                size: size,
                color: c,
              ),
          ],
        ),
      ),
    );
  }

  static String _fmt(double r) =>
      r == r.roundToDouble() ? '${r.round()}' : r.toStringAsFixed(1);
}

/// Tappable 1-5 star input. Pass 0 for "nothing chosen yet".
class StarRatingInput extends StatelessWidget {
  const StarRatingInput({
    super.key,
    required this.value,
    required this.onChanged,
    this.size = 36,
  });

  final int value;
  final ValueChanged<int> onChanged;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.tertiary;
    return Semantics(
      container: true,
      label: 'Rating',
      value: value == 0 ? 'Not chosen yet' : '$value out of 5',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 1; i <= 5; i++)
            IconButton(
              key: Key('star-$i'),
              tooltip: '$i star${i == 1 ? '' : 's'}',
              iconSize: size,
              color: c,
              isSelected: value == i,
              icon: Icon(value >= i ? Icons.star : Icons.star_border),
              onPressed: () => onChanged(i),
            ),
        ],
      ),
    );
  }
}
