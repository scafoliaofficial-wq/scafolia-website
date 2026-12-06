import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Motion tokens shared by the public site, so timing feels like one system.
abstract final class Motion {
  static const fast = Duration(milliseconds: 180);
  static const medium = Duration(milliseconds: 420);
  static const reveal = Duration(milliseconds: 750);
  static const slow = Duration(milliseconds: 1200);

  /// Quick start, long gentle settle (similar to CSS cubic-bezier(.22,1,.36,1)).
  static const settle = Cubic(0.22, 1, 0.36, 1);
}

/// True when the visitor asked the system for reduced motion
/// (`prefers-reduced-motion: reduce` in the browser).
bool reduceMotion(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

// ---------------------------------------------------------------------------
// In-view detection
// ---------------------------------------------------------------------------

/// Wrap a scrolling page in this. Descendant [InView] widgets are told once
/// when they first come near the viewport. Checks run at most once per frame,
/// only while something is still waiting, so a fully revealed page costs
/// nothing on scroll.
class InViewScope extends StatefulWidget {
  const InViewScope({super.key, required this.child});
  final Widget child;

  @override
  State<InViewScope> createState() => _InViewScopeState();
}

class _InViewScopeState extends State<InViewScope> {
  final _waiting = <_InViewState>{};
  bool _scheduled = false;

  void _add(_InViewState s) {
    _waiting.add(s);
    _schedule();
  }

  void _remove(_InViewState s) => _waiting.remove(s);

  void _schedule() {
    if (_scheduled || _waiting.isEmpty) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted) return;
      final viewport = MediaQuery.sizeOf(context).height;
      for (final s in _waiting.toList()) {
        if (s._check(viewport)) _waiting.remove(s);
      }
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  @override
  Widget build(BuildContext context) {
    // Depend on the window size so a resize re-checks waiting widgets.
    MediaQuery.sizeOf(context);
    _schedule();
    return _buildListener();
  }

  Widget _buildListener() => NotificationListener<Notification>(
    onNotification: (n) {
      if (n is ScrollNotification || n is SizeChangedLayoutNotification) {
        _schedule();
      }
      return false;
    },
    child: _InViewRegistry(state: this, child: widget.child),
  );
}

class _InViewRegistry extends InheritedWidget {
  const _InViewRegistry({required this.state, required super.child});
  final _InViewScopeState state;

  @override
  bool updateShouldNotify(_InViewRegistry old) => false;
}

/// Builds [builder] with `visible == false` until this widget first comes
/// within [margin] pixels of the viewport, then `true` for good.
///
/// Fails open: with no [InViewScope] above it, or if the position cannot be
/// read, it reports visible straight away, so content is never stuck hidden.
class InView extends StatefulWidget {
  const InView({
    super.key,
    required this.builder,
    this.margin = 0,
    this.threshold = 0.12,
  });

  final Widget Function(BuildContext context, bool visible) builder;

  /// Start early by this many pixels below the fold (use for lazy media).
  final double margin;

  /// Fraction of the viewport height the top must pass before it counts.
  final double threshold;

  @override
  State<InView> createState() => _InViewState();
}

class _InViewState extends State<InView> {
  bool _visible = false;
  _InViewScopeState? _scope;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_visible) return;
    final registry = context.getInheritedWidgetOfExactType<_InViewRegistry>();
    if (registry == null) {
      _visible = true; // no scope: never hide content
      return;
    }
    if (_scope != registry.state) {
      _scope?._remove(this);
      _scope = registry.state.._add(this);
    }
  }

  /// Returns true once visible (and stops being checked).
  bool _check(double viewport) {
    if (!mounted) return true;
    try {
      final box = context.findRenderObject();
      if (box is! RenderBox || !box.hasSize || !box.attached) return false;
      final top = box.localToGlobal(Offset.zero).dy;
      final bottom = top + box.size.height;
      final trigger = viewport * (1 - widget.threshold) + widget.margin;
      if (top < trigger && bottom > -widget.margin) {
        setState(() => _visible = true);
        return true;
      }
      return false;
    } catch (_) {
      setState(() => _visible = true);
      return true;
    }
  }

  @override
  void dispose() {
    _scope?._remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _visible);
}

// ---------------------------------------------------------------------------
// Entrance effects
// ---------------------------------------------------------------------------

/// Fades and lifts [child] into place the first time it scrolls into view.
/// Uses only opacity and transform. Reduced motion: shown immediately.
class Reveal extends StatelessWidget {
  const Reveal({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.offset = 28,
    this.duration = Motion.reveal,
  });

  final Widget child;
  final Duration delay;
  final double offset;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return child;
    return InView(
      builder: (context, visible) => _Entrance(
        play: visible,
        delay: delay,
        duration: duration,
        // alwaysIncludeSemantics: content waiting to be revealed stays in the
        // accessibility tree, so screen readers and keyboard users reach it.
        builder: (t, child) => Opacity(
          opacity: t,
          alwaysIncludeSemantics: true,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * offset),
            child: child,
          ),
        ),
        child: child,
      ),
    );
  }
}

/// Uncovers [child] from the bottom edge while it settles from a slight zoom:
/// a masked image reveal. Reduced motion: shown immediately.
class MaskReveal extends StatelessWidget {
  const MaskReveal({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = Motion.slow,
  });

  final Widget child;
  final Duration delay;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return child;
    return InView(
      threshold: 0.08,
      builder: (context, visible) => _Entrance(
        play: visible,
        delay: delay,
        duration: duration,
        builder: (t, child) => ClipRect(
          clipper: _FromBottomClipper(t),
          child: Transform.scale(scale: 1.12 - 0.12 * t, child: child),
        ),
        child: child,
      ),
    );
  }
}

class _FromBottomClipper extends CustomClipper<Rect> {
  const _FromBottomClipper(this.t);
  final double t;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, size.height * (1 - t), size.width, size.height);

  @override
  bool shouldReclip(_FromBottomClipper old) => old.t != t;
}

/// Runs a single 0 -> 1 animation once [play] turns true (after [delay]).
class _Entrance extends StatefulWidget {
  const _Entrance({
    required this.play,
    required this.delay,
    required this.duration,
    required this.builder,
    required this.child,
  });

  final bool play;
  final Duration delay;
  final Duration duration;
  final Widget Function(double t, Widget child) builder;
  final Widget child;

  @override
  State<_Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<_Entrance>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: widget.duration);
  late final _curve = CurvedAnimation(parent: _c, curve: Motion.settle);
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.play) _start();
  }

  @override
  void didUpdateWidget(_Entrance old) {
    super.didUpdateWidget(old);
    if (widget.play && !old.play) _start();
  }

  void _start() {
    if (widget.delay == Duration.zero) {
      _c.forward();
    } else {
      _timer = Timer(widget.delay, () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _curve,
    child: widget.child,
    builder: (context, child) => widget.builder(_curve.value, child!),
  );
}

/// Builds [child] only once it is within about a screen of the viewport,
/// showing [placeholder] until then. Keeps below-the-fold images and video
/// from downloading on first load.
class LazyMedia extends StatelessWidget {
  const LazyMedia({
    super.key,
    required this.child,
    this.placeholder,
    this.screens = 1,
  });

  final Widget child;
  final Widget? placeholder;

  /// How far ahead to start loading, in viewport heights. Use a small value
  /// for heavy media such as video.
  final double screens;

  @override
  Widget build(BuildContext context) => InView(
    margin: MediaQuery.sizeOf(context).height * screens,
    threshold: 0,
    // Default placeholder: an empty SizedBox fills a fixed-size parent (such
    // as an AspectRatio) but stays zero-sized in a scrolling column, so it
    // never asks for infinite height.
    builder: (context, visible) =>
        visible ? child : (placeholder ?? const SizedBox()),
  );
}

// ---------------------------------------------------------------------------
// Microinteractions
// ---------------------------------------------------------------------------

/// Reports hover (mouse) and keyboard focus to [builder], for hover states
/// that also work with Tab navigation. Touch gets the normal ink response.
class HoverFocus extends StatefulWidget {
  const HoverFocus({super.key, required this.builder});
  final Widget Function(BuildContext context, bool active) builder;

  @override
  State<HoverFocus> createState() => _HoverFocusState();
}

class _HoverFocusState extends State<HoverFocus> {
  bool _hover = false;
  bool _focus = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => _hover = true),
    onExit: (_) => setState(() => _hover = false),
    child: Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (f) => setState(() => _focus = f),
      child: widget.builder(context, _hover || _focus),
    ),
  );
}

/// Text link with an arrow that slides forward on hover and focus.
class ArrowLink extends StatelessWidget {
  const ArrowLink({
    super.key,
    required this.label,
    required this.onPressed,
    this.color,
  });

  final String label;
  final VoidCallback onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    final style = Theme.of(context).textTheme.labelLarge
        ?.copyWith(color: c, fontWeight: FontWeight.w600, letterSpacing: 0.4);
    return HoverFocus(
      builder: (context, active) => TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: c,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
          minimumSize: const Size(48, 48),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: style),
            const SizedBox(width: 8),
            AnimatedSlide(
              offset: Offset(active ? 0.35 : 0, 0),
              duration: Motion.fast,
              curve: Curves.easeOut,
              child: Icon(Icons.arrow_forward, size: 18, color: c),
            ),
          ],
        ),
      ),
    );
  }
}
