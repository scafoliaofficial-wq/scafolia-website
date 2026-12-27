import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/text/site_text.dart';

/// Compares two images: drag the handle (finger or mouse) to reveal more of
/// [before] on the left or [after] on the right. Arrow keys also move it.
class BeforeAfterSlider extends StatefulWidget {
  const BeforeAfterSlider({
    super.key,
    required this.before,
    required this.after,
    this.initial = 0.5,
    this.aspectRatio = 4 / 3,
  });

  final Widget before;
  final Widget after;

  /// Starting handle position, 0 (all "after") to 1 (all "before").
  final double initial;
  final double aspectRatio;

  @override
  State<BeforeAfterSlider> createState() => _BeforeAfterSliderState();
}

class _BeforeAfterSliderState extends State<BeforeAfterSlider> {
  late double _pos = widget.initial.clamp(0.0, 1.0);
  final _focus = FocusNode(debugLabel: 'before-after-slider');

  @override
  void initState() {
    super.initState();
    // Redraw when focus arrives or leaves so the focus ring shows.
    _focus.addListener(_onFocusChange);
  }

  void _onFocusChange() => setState(() {});

  @override
  void dispose() {
    _focus.removeListener(_onFocusChange);
    _focus.dispose();
    super.dispose();
  }

  void _setFromDx(double dx, double width) =>
      setState(() => _pos = (dx / width).clamp(0.0, 1.0));

  void _nudge(double delta) =>
      setState(() => _pos = (_pos + delta).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AspectRatio(
      aspectRatio: widget.aspectRatio,
      child: LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth;
          return Semantics(
            slider: true,
            label: tx('a11y.compare'),
            value: tx('a11y.compare_value', {'percent': (_pos * 100).round()}),
            increasedValue: tx('a11y.compare_value', {
              'percent': ((_pos + 0.1).clamp(0.0, 1.0) * 100).round(),
            }),
            decreasedValue: tx('a11y.compare_value', {
              'percent': ((_pos - 0.1).clamp(0.0, 1.0) * 100).round(),
            }),
            focusable: true,
            focused: _focus.hasFocus,
            onIncrease: () => _nudge(0.1),
            onDecrease: () => _nudge(-0.1),
            child: Focus(
              focusNode: _focus,
              onKeyEvent: (node, event) {
                if (event is KeyUpEvent) return KeyEventResult.ignored;
                if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
                  _nudge(-0.05);
                  return KeyEventResult.handled;
                }
                if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
                  _nudge(0.05);
                  return KeyEventResult.handled;
                }
                if (event.logicalKey == LogicalKeyboardKey.home) {
                  setState(() => _pos = 0);
                  return KeyEventResult.handled;
                }
                if (event.logicalKey == LogicalKeyboardKey.end) {
                  setState(() => _pos = 1);
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: GestureDetector(
                key: const Key('before-after-slider'),
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) {
                  _focus.requestFocus();
                  _setFromDx(d.localPosition.dx, w);
                },
                onHorizontalDragStart: (d) => _setFromDx(d.localPosition.dx, w),
                onHorizontalDragUpdate: (d) =>
                    _setFromDx(d.localPosition.dx, w),
                child: MouseRegion(
                  cursor: SystemMouseCursors.resizeLeftRight,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      widget.after,
                      ClipRect(
                        clipper: _LeftClipper(_pos),
                        child: widget.before,
                      ),
                      Positioned(
                        left: _pos * w - 1,
                        top: 0,
                        bottom: 0,
                        child: Container(width: 2, color: Colors.white),
                      ),
                      Positioned(
                        left: _pos * w - 20,
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: Container(
                            key: const Key('slider-handle'),
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: scheme.primary,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                            child: Icon(
                              Icons.swap_horiz,
                              color: scheme.onPrimary,
                            ),
                          ),
                        ),
                      ),
                      if (_focus.hasFocus)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: DecoratedBox(
                              key: const Key('slider-focus-ring'),
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: scheme.primary,
                                  width: 3,
                                ),
                              ),
                            ),
                          ),
                        ),
                      Positioned(
                        left: 8,
                        top: 8,
                        child: _Tag(tx('transformations.before')),
                      ),
                      Positioned(
                        right: 8,
                        top: 8,
                        child: _Tag(tx('transformations.after')),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Shows only the part of the child left of [fraction] of its width.
class _LeftClipper extends CustomClipper<Rect> {
  _LeftClipper(this.fraction);
  final double fraction;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * fraction, size.height);

  @override
  bool shouldReclip(_LeftClipper old) => old.fraction != fraction;
}

class _Tag extends StatelessWidget {
  const _Tag(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: Colors.black54,
      borderRadius: BorderRadius.circular(4),
    ),
    child: Text(
      text,
      style: const TextStyle(color: Colors.white, fontSize: 12),
    ),
  );
}
