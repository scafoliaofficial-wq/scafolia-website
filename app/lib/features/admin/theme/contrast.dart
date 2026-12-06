import 'package:material_ui/material_ui.dart';

import '../../theme/build_theme.dart';
import '../../theme/theme_config.dart';

/// WCAG 2.x contrast ratio between two colors: 1 (identical) to 21 (black on
/// white). Order does not matter.
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

/// Minimum for normal-size text (WCAG AA).
const double minTextContrast = 4.5;

/// Minimum for buttons, icons and large text (WCAG AA).
const double minUiContrast = 3.0;

/// One pair of colors that sit on each other on the site.
class ContrastCheck {
  const ContrastCheck({
    required this.label,
    required this.ratio,
    required this.minimum,
  });

  final String label;
  final double ratio;
  final double minimum;

  bool get passes => ratio >= minimum;

  /// "4.1:1", one decimal, rounded down so a failing 4.49 never shows as "4.5".
  String get ratioText => '${(ratio * 10).floor() / 10}:1';
}

/// Checks the pairs that matter for readability:
/// - text on the page background and on cards (4.5:1),
/// - the primary color on cards, where it is used for buttons and links (3:1).
///
/// Colors that cannot be parsed are skipped (the hex fields report those).
List<ContrastCheck> checkContrast(ThemeConfig c) {
  Color? parse(String s) {
    try {
      return parseHexColor(s);
    } on FormatException {
      return null;
    }
  }

  final text = parse(c.textPrimary);
  final background = parse(c.backgroundColor);
  final surface = parse(c.surfaceColor);
  final primary = parse(c.primaryColor);
  return [
    if (text != null && background != null)
      ContrastCheck(
        label: 'Text on background',
        ratio: contrastRatio(text, background),
        minimum: minTextContrast,
      ),
    if (text != null && surface != null)
      ContrastCheck(
        label: 'Text on cards',
        ratio: contrastRatio(text, surface),
        minimum: minTextContrast,
      ),
    if (primary != null && surface != null)
      ContrastCheck(
        label: 'Primary on cards',
        ratio: contrastRatio(primary, surface),
        minimum: minUiContrast,
      ),
  ];
}
