import 'package:material_ui/material_ui.dart';

/// The site's colors, taken from the logo. To change the theme, edit these.
abstract final class SiteColors {
  /// Page background: the logo's near-black.
  static const background = Color(0xFF010206);

  /// App bar, cards and sheets.
  static const surface = Color(0xFF10140F);

  /// Buttons, links and prices: the logo's gold.
  static const primary = Color(0xFFC9A46A);
  static const onPrimary = Color(0xFF000000);

  /// A lighter gold, for badges.
  static const primaryContainer = Color(0xFFDDBD88);

  /// Leaf green.
  static const accent = Color(0xFF7FA36B);

  static const text = Color(0xFFF3EBDD);
}

/// The one theme of the whole site, admin included.
ThemeData buildSiteTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: SiteColors.primary,
        // Dark derived shades (borders, muted text, menus) to suit the
        // near-black background.
        brightness: Brightness.dark,
      ).copyWith(
        primary: SiteColors.primary,
        onPrimary: SiteColors.onPrimary,
        primaryContainer: SiteColors.primaryContainer,
        onPrimaryContainer: SiteColors.onPrimary,
        secondary: SiteColors.accent,
        onSecondary: SiteColors.onPrimary,
        // Selected chips and quiet buttons: deep leaf green.
        secondaryContainer: const Color(0xFF26361F),
        onSecondaryContainer: const Color(0xFFD3E6C4),
        surface: SiteColors.surface,
        onSurface: SiteColors.text,
        // Green-black steps for bands, cards and menus.
        surfaceContainerLowest: const Color(0xFF060805),
        surfaceContainerLow: const Color(0xFF0B0F0A),
        surfaceContainer: const Color(0xFF131812),
        surfaceContainerHigh: const Color(0xFF191F17),
        surfaceContainerHighest: const Color(0xFF20271D),
        outlineVariant: const Color(0xFF2F382B),
      );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: SiteColors.background,
    cardTheme: CardThemeData(
      color: scheme.surfaceContainer,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
  );
  return base.copyWith(textTheme: brandTextTheme(base.textTheme));
}

/// [base] with roomier form fields and buttons for the public pages. The admin
/// keeps the compact defaults.
ThemeData publicTheme(ThemeData base) {
  final scheme = base.colorScheme;
  OutlineInputBorder border(Color c, [double width = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: BorderSide(color: c, width: width),
  );
  const button = ButtonStyle(
    minimumSize: WidgetStatePropertyAll(Size(64, 48)),
    padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 24)),
  );
  return base.copyWith(
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: scheme.surfaceContainer,
      border: border(scheme.outline),
      enabledBorder: border(scheme.outline),
      focusedBorder: border(scheme.primary, 2),
      errorBorder: border(scheme.error),
      focusedErrorBorder: border(scheme.error, 2),
    ),
    filledButtonTheme: const FilledButtonThemeData(style: button),
    outlinedButtonTheme: const OutlinedButtonThemeData(style: button),
    chipTheme: base.chipTheme.copyWith(
      shape: const StadiumBorder(),
      side: BorderSide(color: scheme.outlineVariant),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
    ),
  );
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
