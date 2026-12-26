import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/theme/build_theme.dart';
import 'package:material_ui/material_ui.dart';

/// WCAG contrast ratio, 1 to 21.
double contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  final theme = buildSiteTheme();
  final scheme = theme.colorScheme;

  test('the theme uses the logo colors on a dark base', () {
    expect(theme.brightness, Brightness.dark);
    expect(theme.scaffoldBackgroundColor, SiteColors.background);
    expect(scheme.primary, SiteColors.primary);
    expect(scheme.secondary, SiteColors.accent);
    expect(scheme.surface, SiteColors.surface);
    expect(scheme.onSurface, SiteColors.text);
  });

  test('text is readable (4.5:1) wherever it sits', () {
    final pairs = {
      'text on page': (scheme.onSurface, theme.scaffoldBackgroundColor),
      'text on surface': (scheme.onSurface, scheme.surface),
      'text on cards': (scheme.onSurface, scheme.surfaceContainerLow),
      'muted text on page': (
        scheme.onSurfaceVariant,
        theme.scaffoldBackgroundColor,
      ),
      'links on cards': (scheme.primary, scheme.surfaceContainerLow),
      'button text': (scheme.onPrimary, scheme.primary),
      'badge text': (scheme.onPrimaryContainer, scheme.primaryContainer),
      'text on accent': (scheme.onSecondary, scheme.secondary),
    };
    pairs.forEach((name, p) {
      expect(contrast(p.$1, p.$2), greaterThanOrEqualTo(4.5), reason: name);
    });
  });
}
