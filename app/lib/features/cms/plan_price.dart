import 'package:material_ui/material_ui.dart';

/// One line of a care plan's price: a tank size with its price, or free text
/// such as "From ₹1,500/month" (then [price] is null).
typedef PlanPriceLine = ({String label, String? price});

// "₹1500", "Rs. 1,500", "₹1,500 - ₹2,000", then "/month", "per visit" or "+".
const _amount = r'(?:₹|Rs\.?|INR)\s*(?:\d{1,3}(?:,\d{2})*,\d{3}|\d+)(?:\.\d+)?';
final _price = RegExp(
  '$_amount(?:\\s*[-–—]\\s*$_amount)?'
  r'(?:\s*/\s*[A-Za-z]+|\s+per\s+[A-Za-z]+|\s*\+)?',
  caseSensitive: false,
);

final _tankSize = RegExp(
  r'''\d\s*(?:ft|feet|foot|inch(?:es)?|in|cm|mm|m|l|lit(?:er|re)s?|gal(?:lons?)?|["'])(?![A-Za-z])''',
  caseSensitive: false,
);

/// Splits "1-2ft: ₹1500 3-4ft: ₹2500" into its pairs, each as it was typed.
/// Null when [line] is anything else, so no text is ever lost.
List<({String label, String price, String source})>? _pairs(String line) {
  final pairs = <({String label, String price, String source})>[];
  var start = 0;
  for (final m in _price.allMatches(line)) {
    // Drops what joins two pairs, e.g. "₹1500, 3-4ft" or "₹1500 | 3-4ft".
    final from = line
        .substring(start, m.start)
        .replaceFirst(RegExp(r'^[\s,;|/•·]+'), '');
    final label = from.replaceFirst(RegExp(r'[\s:=–—-]+$'), '').trim();
    final named = from.trimRight().endsWith(':');
    if (label.isEmpty || !(named || _tankSize.hasMatch(label))) return null;
    final price = m[0]!.trim();
    pairs.add((label: label, price: price, source: '$from$price'));
    start = m.end;
  }
  final rest = line.substring(start).replaceAll(RegExp(r'[\s,;|.•·]+'), '');
  return pairs.isEmpty || rest.isNotEmpty ? null : pairs;
}

Iterable<String> _lines(String text) =>
    text.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty);

/// The price text with one size and price per line. Older plans have them all
/// on one line; everything else keeps the lines it has.
String onePricePerLine(String text) => [
  for (final line in _lines(text))
    ...(_pairs(line)?.map((p) => p.source) ?? [line]),
].join('\n');

/// "1-2ft" as "1–2 ft".
String _tidySize(String s) => s
    .replaceAllMapped(RegExp(r'(\d)\s*[-–—]\s*(?=\d)'), (m) => '${m[1]}–')
    .replaceAllMapped(
      RegExp(r'(\d)(?=(?:ft|feet|cm|inch|in)\b)', caseSensitive: false),
      (m) => '${m[1]} ',
    );

/// "₹1500" as "₹1,500" and "₹150000" as "₹1,50,000".
String _tidyPrice(String s) => s
    .replaceAll(RegExp(r'₹\s+'), '₹')
    .replaceAllMapped(RegExp(r'(?<![\d,.])\d{4,}(?![\d,])'), (m) {
      final d = m[0]!;
      final head = d
          .substring(0, d.length - 3)
          .replaceAllMapped(RegExp(r'(\d)(?=(?:\d{2})+$)'), (g) => '${g[1]},');
      return '$head,${d.substring(d.length - 3)}';
    });

/// The rows to show for a plan's saved price text. Only spacing, dashes and
/// thousands commas of size-and-price pairs are tidied, never the values.
List<PlanPriceLine> planPriceLines(String? text) => [
  for (final line in _lines(text ?? ''))
    ...(_pairs(line)?.map<PlanPriceLine>(
          (p) => (label: _tidySize(p.label), price: _tidyPrice(p.price)),
        ) ??
        [(label: line, price: null)]),
];

/// A care plan's price on the public site: one row per tank size, with the
/// size on the left and its price on the right.
class PlanPrice extends StatelessWidget {
  const PlanPrice(this.text, {super.key, this.style});

  final String text;

  /// For prices and free text. Tank sizes use its size in the text color.
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final lines = planPriceLines(text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, line) in lines.indexed)
          if (line.price case final price?)
            MergeSemantics(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: i == lines.length - 1
                    ? null
                    : BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: scheme.outlineVariant),
                        ),
                      ),
                // A Wrap, so very large text puts the price under its size
                // instead of overflowing.
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 16,
                  children: [
                    Text(
                      line.label,
                      style: style?.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    Text(price, style: style),
                  ],
                ),
              ),
            )
          else
            Text(line.label, style: style),
      ],
    );
  }
}
