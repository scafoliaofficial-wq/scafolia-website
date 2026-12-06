import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/theme/theme_config.dart';
import 'package:goldfish_aquarium/features/theme/theme_repository.dart';

void main() {
  const row = {
    'id': 1,
    'theme_name': 'Koi',
    'primary_color': '#DC2626',
    'primary_hover': '#B91C1C',
    'accent_color': '#F59E0B',
    'surface_color': '#FFFFFF',
    'background_color': '#FEF2F2',
    'text_primary': '#450A0A',
  };

  test('returns the stored theme', () async {
    final repo = ThemeRepository(() async => row);
    final cfg = await repo.fetch();
    expect(cfg.themeName, 'Koi');
    expect(cfg.primaryColor, '#DC2626');
  });

  test('falls back when the row is missing', () async {
    final repo = ThemeRepository(() async => null);
    expect(await repo.fetch(), ThemeConfig.fallback);
  });

  test('falls back when the request throws', () async {
    final repo = ThemeRepository(() async => throw Exception('offline'));
    expect(await repo.fetch(), ThemeConfig.fallback);
  });

  test('falls back when the row is malformed', () async {
    final repo = ThemeRepository(() async => {'theme_name': 'Broken'});
    expect(await repo.fetch(), ThemeConfig.fallback);
  });
}
