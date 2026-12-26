import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import 'motion.dart';

/// Gives a page a scroll controller that glides on mouse-wheel steps.
///
/// Flutter jumps a whole step per wheel notch, which looks like stutter.
/// Touch, trackpads (already fine-grained) and reduced motion are unchanged.
class SmoothScroll extends StatefulWidget {
  const SmoothScroll({super.key, required this.builder});
  final Widget Function(BuildContext context, ScrollController controller)
  builder;

  @override
  State<SmoothScroll> createState() => _SmoothScrollState();
}

class _SmoothScrollState extends State<SmoothScroll> {
  final _controller = _SmoothScrollController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller.enabled = !reduceMotion(context);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    // Runs before the scroll view acts on the event, which only happens once
    // every listener has seen it.
    onPointerSignal: (e) =>
        _controller.wheel = e.kind == PointerDeviceKind.mouse,
    child: widget.builder(context, _controller),
  );
}

class _SmoothScrollController extends ScrollController {
  bool enabled = true;

  /// Whether the latest scroll event came from a mouse wheel.
  bool wheel = false;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _SmoothScrollPosition(
    owner: this,
    physics: physics,
    context: context,
    oldPosition: oldPosition,
  );
}

class _SmoothScrollPosition extends ScrollPositionWithSingleContext {
  _SmoothScrollPosition({
    required this.owner,
    required super.physics,
    required super.context,
    super.oldPosition,
  });

  final _SmoothScrollController owner;

  /// Where the current glide ends, so quick notches add up.
  double _target = 0;

  @override
  void pointerScroll(double delta) {
    if (delta == 0 || !owner.enabled || !owner.wheel) {
      super.pointerScroll(delta);
      return;
    }
    final from = activity is DrivenScrollActivity ? _target : pixels;
    _target = (from + delta).clamp(minScrollExtent, maxScrollExtent);
    if (_target == pixels) return;
    animateTo(
      _target,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }
}
