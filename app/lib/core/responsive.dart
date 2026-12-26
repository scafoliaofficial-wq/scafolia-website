import 'package:material_ui/material_ui.dart';

/// Layout breakpoints: mobile < 600 <= tablet < 1024 <= desktop.
enum ScreenSize { mobile, tablet, desktop }

abstract final class Breakpoints {
  static const double tablet = 600;
  static const double desktop = 1024;

  /// Widest the page content grows; wider screens get side margins.
  static const double contentMaxWidth = 1200;
}

ScreenSize screenSizeFor(double width) {
  if (width >= Breakpoints.desktop) return ScreenSize.desktop;
  if (width >= Breakpoints.tablet) return ScreenSize.tablet;
  return ScreenSize.mobile;
}

extension ResponsiveContext on BuildContext {
  ScreenSize get screenSize => screenSizeFor(MediaQuery.sizeOf(this).width);
  bool get isMobile => screenSize == ScreenSize.mobile;
  bool get isDesktop => screenSize == ScreenSize.desktop;

  /// Picks a value per screen size; tablet falls back to mobile, then desktop
  /// falls back to tablet, when not given.
  T responsive<T>({required T mobile, T? tablet, T? desktop}) =>
      switch (screenSize) {
        ScreenSize.mobile => mobile,
        ScreenSize.tablet => tablet ?? mobile,
        ScreenSize.desktop => desktop ?? tablet ?? mobile,
      };
}

/// Centers content and caps its width, with page padding that grows with the screen.
class ResponsiveContainer extends StatelessWidget {
  const ResponsiveContainer({
    super.key,
    required this.child,
    this.maxWidth = Breakpoints.contentMaxWidth,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final horizontal = context.responsive(
      mobile: 16.0,
      tablet: 24.0,
      desktop: 32.0,
    );
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: horizontal),
          // Full width, so narrow content starts at the left gutter instead
          // of floating in the middle.
          child: SizedBox(width: double.infinity, child: child),
        ),
      ),
    );
  }
}
