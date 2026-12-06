import 'package:freezed_annotation/freezed_annotation.dart';

part 'theme_config.freezed.dart';
part 'theme_config.g.dart';

/// Mirrors the single row (id = 1) of `site_theme_config`.
/// Colors are `#RRGGBB` strings, exactly as stored in the database.
@freezed
abstract class ThemeConfig with _$ThemeConfig {
  const factory ThemeConfig({
    required String themeName,
    required String primaryColor,
    required String primaryHover,
    required String accentColor,
    required String surfaceColor,
    required String backgroundColor,
    required String textPrimary,
    DateTime? updatedAt,
  }) = _ThemeConfig;

  factory ThemeConfig.fromJson(Map<String, dynamic> json) =>
      _$ThemeConfigFromJson(json);

  /// Used until the row loads, or when it cannot be loaded. Matches the
  /// "Forest" seed row, so visitors see no color flash on first load.
  static const fallback = ThemeConfig(
    themeName: 'Forest',
    primaryColor: '#15803D',
    primaryHover: '#166534',
    accentColor: '#CA8A04',
    surfaceColor: '#FFFFFF',
    backgroundColor: '#F0FDF4',
    textPrimary: '#14532D',
  );
}
