import 'package:flutter/semantics.dart' show OrdinalSortKey;
import 'package:material_ui/material_ui.dart';

import '../../core/site_info.dart';
import '../../shared/motion.dart';
import '../theme/build_theme.dart';

/// Layout and motion pieces for the homepage, which sits over the aquarium
/// (see aquarium_backdrop.dart).

/// The logo's black.
const sceneInk = Color(SiteInfo.brandBlack);

/// Gold from the logo: accents, links and the main button over the dark page.
const sceneGold = Color(0xFFC9A46A);

/// The page's colours on the dark aquarium: white text, gold accents, dark
/// cards. Keeps the site's fonts and its accent colour.
ThemeData sceneTheme(ThemeData base) {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: base.colorScheme.primary,
        brightness: Brightness.dark,
      ).copyWith(
        primary: sceneGold,
        onPrimary: sceneInk,
        secondary: base.colorScheme.secondary,
        onSecondary: base.colorScheme.onSecondary,
        surface: const Color(0xFF1B1D20),
        onSurface: Colors.white,
        onSurfaceVariant: const Color(0xD9FFFFFF),
        surfaceContainerLowest: const Color(0xFF131416),
        surfaceContainerLow: const Color(0xFF1B1D20),
        surfaceContainer: const Color(0xFF212327),
        surfaceContainerHigh: const Color(0xFF27292D),
        surfaceContainerHighest: const Color(0xFF2E3034),
        outline: const Color(0x80FFFFFF),
        outlineVariant: const Color(0x33FFFFFF),
      );
  final dark = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: sceneInk,
    extensions: base.extensions.values,
  );
  return dark.copyWith(textTheme: brandTextTheme(dark.textTheme));
}

/// An outer side of the screen.
enum SceneSide { left, right }

/// Slides [child] in from [from] by a few pixels while fading it in, tied to
/// the scroll: it starts as it enters at the bottom of the screen and has
/// settled by the time it is a third of the way up, so it is still wherever
/// it is read or used. Scrolling back reverses it. Reduced motion: no effect.
class SideEnter extends StatefulWidget {
  const SideEnter({super.key, required this.from, required this.child});

  final SceneSide from;
  final Widget child;

  @override
  State<SideEnter> createState() => _SideEnterState();
}

class _SideEnterState extends State<SideEnter> {
  final _t = ValueNotifier<double>(0);
  ScrollPosition? _position;
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = reduceMotion(context);
    final position = Scrollable.maybeOf(context)?.position;
    if (position != _position) {
      _position?.removeListener(_update);
      _position = position?..addListener(_update);
    }
    if (position == null) _t.value = 1; // not in a scroll view: just show it
    WidgetsBinding.instance.addPostFrameCallback((_) => _update());
  }

  @override
  void dispose() {
    _position?.removeListener(_update);
    _t.dispose();
    super.dispose();
  }

  void _update() {
    if (!mounted) return;
    final position = _position;
    final box = context.findRenderObject();
    final viewport = Scrollable.maybeOf(context)?.context.findRenderObject();
    if (position == null ||
        !position.hasViewportDimension ||
        box is! RenderBox ||
        !box.attached ||
        viewport is! RenderBox) {
      return;
    }
    final top = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
    final screen = position.viewportDimension;
    // Phones: a shorter entrance.
    final span = screen * (MediaQuery.sizeOf(context).width < 600 ? 0.2 : 0.3);
    _t.value = ((screen - top) / span).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    if (_still) return widget.child;
    final distance =
        (MediaQuery.sizeOf(context).width < 600 ? 16.0 : 32.0) *
        (widget.from == SceneSide.left ? -1 : 1);
    return ValueListenableBuilder<double>(
      valueListenable: _t,
      child: widget.child,
      builder: (context, t, child) {
        final e = Curves.easeOutCubic.transform(t);
        if (e == 1) return child!;
        return Opacity(
          opacity: e,
          alwaysIncludeSemantics: true,
          child: Transform.translate(
            offset: Offset((1 - e) * distance, 0),
            child: child,
          ),
        );
      },
    );
  }
}

/// How a desktop panel sets itself off from the aquarium behind it.
enum SceneShade {
  /// No shade: for a short headline or content that brings its own surface.
  none,

  /// A dark shade from the outer edge of the screen to just past the text,
  /// fading out towards the middle and above and below.
  glow,

  /// A solid dark surface: for controls that need a calm, stable area
  /// (comparison sliders, plan cards).
  surface,
}

/// How far a panel's shade reaches past its text towards the middle, and
/// above and below it.
const _fadeIn = 160.0;
const _fadeOut = 96.0;

/// A dark shade strongest at the [from] edge and fading out towards the
/// other side, and softly at the top and bottom: makes text readable over
/// the bright plants and rocks while leaving the rest of the tank alone.
class SceneShadeBox extends StatelessWidget {
  const SceneShadeBox({super.key, required this.from, this.strength = 0.86});

  final SceneSide from;

  /// Opacity of the shade at its darkest.
  final double strength;

  @override
  Widget build(BuildContext context) {
    final dark = sceneInk.withValues(alpha: strength);
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (rect) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0x00FFFFFF),
          Color(0xFFFFFFFF),
          Color(0xFFFFFFFF),
          Color(0x00FFFFFF),
        ],
        stops: [0, 0.18, 0.82, 1],
      ).createShader(rect),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: from == SceneSide.left
                ? Alignment.centerLeft
                : Alignment.centerRight,
            end: from == SceneSide.left
                ? Alignment.centerRight
                : Alignment.centerLeft,
            colors: [
              dark,
              dark.withValues(alpha: strength * 0.8),
              dark.withValues(alpha: 0),
            ],
            stops: const [0, 0.72, 1],
          ),
        ),
      ),
    );
  }
}

/// Phones and tablets: a small dark shade behind text as it scrolls over the
/// tank, fading out over [feather] at its top and bottom. Give [child] that
/// much padding, so the text itself always has the full shade. Over the
/// charcoal around the tank it is barely visible.
class SceneVeil extends StatelessWidget {
  const SceneVeil({
    super.key,
    required this.child,
    this.strength = 0.62,
    this.feather = 28,
  });

  final Widget child;

  /// Opacity of the shade behind the text.
  final double strength;
  final double feather;

  @override
  Widget build(BuildContext context) {
    final dark = sceneInk.withValues(alpha: strength);
    final clear = sceneInk.withValues(alpha: 0);
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: LayoutBuilder(
              builder: (context, c) {
                final h = c.maxHeight;
                if (h <= 0) return const SizedBox.shrink();
                final f = (feather / h).clamp(0.0, 0.5);
                return DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [clear, dark, dark, clear],
                      stops: [0, f, 1 - f, 1],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// A desktop section over the aquarium: [child] in the outer part of [side],
/// with the middle of the screen left open, and an optional [aside] in the
/// outer part of the other side. At least [minHeight] screens tall, content
/// centred vertically, so each section gets its own view of the tank.
class SceneBand extends StatelessWidget {
  const SceneBand({
    super.key,
    required this.side,
    required this.child,
    this.aside,
    this.width = 0.36,
    this.shade = SceneShade.glow,
    this.minHeight = 0.9,
    this.enter = true,
    this.centred = false,
  });

  final SceneSide side;
  final Widget child;
  final Widget? aside;

  /// Panel width as a share of the screen width (kept within 380-1120 px).
  final double width;
  final SceneShade shade;
  final double minHeight;

  /// Slide in from [side] (off for controls that must stay put).
  final bool enter;

  /// Centre the panel instead (for wide panels; [side] and [aside] unused).
  final bool centred;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final margin = (w * 0.04).clamp(40.0, 120.0);
        final panelWidth = (w * width).clamp(380.0, 1120.0);

        Widget panel = SizedBox(width: panelWidth, child: child);
        panel = switch (shade) {
          SceneShade.none => panel,
          SceneShade.glow => Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: side == SceneSide.left ? -margin : -_fadeIn,
                right: side == SceneSide.left ? -_fadeIn : -margin,
                top: -_fadeOut,
                bottom: -_fadeOut,
                child: IgnorePointer(child: SceneShadeBox(from: side)),
              ),
              panel,
            ],
          ),
          SceneShade.surface => DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xEB16171A),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0x1FFFFFFF)),
            ),
            child: Padding(padding: const EdgeInsets.all(36), child: panel),
          ),
        };
        if (enter) panel = SideEnter(from: side, child: panel);

        // Keyboard and screen readers take the panel first, then the aside,
        // whichever side each is on.
        Widget ordered(double order, Widget child) => Semantics(
          sortKey: OrdinalSortKey(order),
          child: FocusTraversalOrder(
            order: NumericFocusOrder(order),
            child: FocusTraversalGroup(child: child),
          ),
        );
        final row = <Widget>[
          ordered(1, panel),
          const Spacer(),
          if (aside != null) ordered(2, aside!),
        ];
        return ConstrainedBox(
          constraints: BoxConstraints(minHeight: screen.height * minHeight),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: margin, vertical: 72),
            child: centred
                ? Center(child: panel)
                : FocusTraversalGroup(
                    policy: OrderedTraversalPolicy(),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: side == SceneSide.left
                          ? row
                          : row.reversed.toList(),
                    ),
                  ),
          ),
        );
      },
    );
  }
}
