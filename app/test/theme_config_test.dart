import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/theme/theme_config.dart';

void main() {
  test('parses a site_theme_config row', () {
    final cfg = ThemeConfig.fromJson({
      'id': 1,
      'theme_name': 'Koi',
      'primary_color': '#DC2626',
      'primary_hover': '#B91C1C',
      'accent_color': '#F59E0B',
      'surface_color': '#FFFFFF',
      'background_color': '#FEF2F2',
      'text_primary': '#450A0A',
      'updated_at': '2026-01-02T03:04:05+00:00',
    });

    expect(cfg.themeName, 'Koi');
    expect(cfg.primaryColor, '#DC2626');
    expect(cfg.backgroundColor, '#FEF2F2');
    expect(cfg.updatedAt, DateTime.utc(2026, 1, 2, 3, 4, 5));
  });

  test('round-trips to snake_case json', () {
    final json = ThemeConfig.fallback.toJson();
    expect(json['primary_hover'], '#0369A1');
    expect(json.containsKey('primaryHover'), isFalse);
    expect(ThemeConfig.fromJson(json), ThemeConfig.fallback);
  });

  test('updated_at is optional', () {
    expect(ThemeConfig.fallback.updatedAt, isNull);
  });
}
