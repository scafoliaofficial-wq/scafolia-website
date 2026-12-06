import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/theme/build_theme.dart';
import 'package:goldfish_aquarium/features/theme/theme_config.dart';

void main() {
  group('parseHexColor', () {
    test('parses #RRGGBB (any case)', () {
      expect(parseHexColor('#0284C7').toARGB32(), 0xFF0284C7);
      expect(parseHexColor('#0284c7').toARGB32(), 0xFF0284C7);
    });

    test('rejects other formats', () {
      for (final bad in ['0284C7', '#FFF', '#0284C7FF', 'red', '', '#GGGGGG']) {
        expect(() => parseHexColor(bad), throwsFormatException, reason: bad);
      }
    });
  });

  test('onColor picks readable text', () {
    expect(onColor(parseHexColor('#FFFFFF')).toARGB32(), 0xFF000000);
    expect(onColor(parseHexColor('#0F172A')).toARGB32(), 0xFFFFFFFF);
  });

  test('buildThemeData maps database colors to the theme', () {
    final theme = buildThemeData(ThemeConfig.fallback);

    expect(theme.colorScheme.primary.toARGB32(), 0xFF15803D);
    expect(theme.colorScheme.secondary.toARGB32(), 0xFFCA8A04);
    expect(theme.colorScheme.surface.toARGB32(), 0xFFFFFFFF);
    expect(theme.colorScheme.onSurface.toARGB32(), 0xFF14532D);
    expect(theme.scaffoldBackgroundColor.toARGB32(), 0xFFF0FDF4);

    final extra = theme.extension<AppColors>()!;
    expect(extra.primaryHover.toARGB32(), 0xFF166534);
    expect(extra.accent.toARGB32(), 0xFFCA8A04);
  });

  test('buildThemeDataSafe falls back on a bad palette', () {
    final bad = ThemeConfig.fallback.copyWith(primaryColor: 'not-a-color');
    expect(() => buildThemeData(bad), throwsFormatException);
    expect(buildThemeDataSafe(bad).colorScheme.primary.toARGB32(), 0xFF15803D);
  });
}
