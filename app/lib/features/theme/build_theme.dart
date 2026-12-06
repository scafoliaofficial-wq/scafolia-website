import 'package:material_ui/material_ui.dart';

import 'theme_config.dart';

/// Parses `#RRGGBB` (the only format the database allows) into an opaque color.
/// Throws [FormatException] for anything else.
Color parseHexColor(String hex) {
  final match = RegExp(r'^#([0-9A-Fa-f]{6})$').firstMatch(hex.trim());
  if (match == null) {
    throw FormatException('Expected a #RRGGBB color', hex);
  }
  return Color(0xFF000000 | int.parse(match.group(1)!, radix: 16));
}

/// Black or white, whichever reads better on [background].
Color onColor(Color background) => background.computeLuminance() > 0.5
    ? const Color(0xFF000000)
    : const Color(0xFFFFFFFF);

/// Theme tokens that have no slot in [ColorScheme] but are part of the design.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({required this.primaryHover, required this.accent});

  final Color primaryHover;
  final Color accent;

  @override
  AppColors copyWith({Color? primaryHover, Color? accent}) => AppColors(
    primaryHover: primaryHover ?? this.primaryHover,
    accent: accent ?? this.accent,
  );

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      primaryHover: Color.lerp(primaryHover, other.primaryHover, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
    );
  }
}

/// Maps the six database colors onto a Material 3 theme.
///
///   primary_color    -> colorScheme.primary
///   primary_hover    -> AppColors.primaryHover (also the primary container)
///   accent_color     -> colorScheme.secondary / AppColors.accent
///   surface_color    -> colorScheme.surface (cards, sheets)
///   background_color -> scaffoldBackgroundColor
///   text_primary     -> colorScheme.onSurface
ThemeData buildThemeData(ThemeConfig config) {
  final primary = parseHexColor(config.primaryColor);
  final hover = parseHexColor(config.primaryHover);
  final accent = parseHexColor(config.accentColor);
  final surface = parseHexColor(config.surfaceColor);
  final background = parseHexColor(config.backgroundColor);
  final text = parseHexColor(config.textPrimary);

  final scheme = ColorScheme.fromSeed(seedColor: primary).copyWith(
    primary: primary,
    onPrimary: onColor(primary),
    primaryContainer: hover,
    onPrimaryContainer: onColor(hover),
    secondary: accent,
    onSecondary: onColor(accent),
    surface: surface,
    onSurface: text,
  );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: background,
    extensions: [AppColors(primaryHover: hover, accent: accent)],
  );
  return base.copyWith(textTheme: brandTextTheme(base.textTheme));
}

/// Font family of the display serif bundled in pubspec.yaml.
const displayFontFamily = 'Cormorant';

/// Display and headline styles use the brand serif (as in the wordmark);
/// titles, body and labels keep the default sans for readability.
TextTheme brandTextTheme(TextTheme t) {
  TextStyle? serif(TextStyle? s, {double height = 1.08}) => s?.copyWith(
    fontFamily: displayFontFamily,
    fontWeight: FontWeight.w600,
    height: height,
    letterSpacing: 0,
  );
  return t.copyWith(
    displayLarge: serif(t.displayLarge, height: 1.0),
    displayMedium: serif(t.displayMedium, height: 1.02),
    displaySmall: serif(t.displaySmall, height: 1.05),
    headlineLarge: serif(t.headlineLarge),
    headlineMedium: serif(t.headlineMedium),
    headlineSmall: serif(t.headlineSmall, height: 1.15),
  );
}

/// Like [buildThemeData] but never throws: a bad palette keeps the app usable.
ThemeData buildThemeDataSafe(ThemeConfig config) {
  try {
    return buildThemeData(config);
  } on FormatException {
    return buildThemeData(ThemeConfig.fallback);
  }
}
