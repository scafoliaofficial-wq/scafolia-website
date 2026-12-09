import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart' show AssetManifest, rootBundle;
import 'package:material_ui/material_ui.dart';

import '../../shared/motion.dart';
import 'aquarium_timeline.dart';

export 'aquarium_timeline.dart';

/// Known up front so the empty tank shows without waiting for the manifest.
/// Also preloaded by web/index.html: keep the two in step.
const aquariumFirstFrame = '${aquariumFrameDir}ezgif-frame-001.jpg';

/// Close to the frames' own backdrop, so the space around them blends in.
const aquariumBackdropColor = Color(0xFF161719);

/// For timing work: build with --dart-define=AQUARIUM_TRACE=true to log
/// each scroll offset, the frame it asks for and the frame shown, to the
/// browser console. Off (and compiled out) otherwise.
const _trace = bool.fromEnvironment('AQUARIUM_TRACE');

/// Frames decoded at a time.
const _batch = 4;

/// The frames are 1536 x 1024. In them, the glass and its stand fill this
/// area ...
const _frameSize = Size(1536, 1024);
const _tankInFrame = Rect.fromLTRB(90, 210, 1444, 822);

/// ... and this is the open water inside the glass, above the rocks and the
/// fish of the finished tank.
const _openWaterInFrame = Rect.fromLTRB(150, 262, 1330, 500);

/// The tank's top and bottom as a share of the frame's height.
const _tankTop = 210 / 1024;
const _tankBottom = 822 / 1024;

/// Phones and tablets: where the aquarium sits, in the scene's coordinates
/// (the top left of the area under the site header).
typedef AquariumStage = ({Rect tank, Rect openWater});

/// Phones and tablets: the frame for a scene of [size], placed so the glass
/// spans the screen (a few pixels of the stand's ends are cut off) and sits
/// a little way down, leaving room for a line of text above it. Never more
/// than a little under half the height (landscape phones).
({Rect frame, AquariumStage stage}) _portraitLayout(Size size) {
  const margin = 8.0;
  final scale = math.min(
    (size.width - 2 * margin) / _tankInFrame.width,
    size.height * 0.45 / _tankInFrame.height,
  );
  final tankTop = math.min(
    math.max(64.0, size.width * 0.3),
    math.max(40.0, size.height * 0.2),
  );
  final frame = Rect.fromLTWH(
    size.width / 2 - _tankInFrame.center.dx * scale,
    tankTop - _tankInFrame.top * scale,
    _frameSize.width * scale,
    _frameSize.height * scale,
  );
  Rect place(Rect r) => Rect.fromLTRB(
    frame.left + r.left * scale,
    frame.top + r.top * scale,
    frame.left + r.right * scale,
    frame.top + r.bottom * scale,
  );
  return (
    frame: frame,
    stage: (tank: place(_tankInFrame), openWater: place(_openWaterInFrame)),
  );
}

/// Phones and tablets: where the tank and the open water in it are on the
/// screen, for sections that compose their text with it. Null on desktop,
/// where the aquarium fills the screen behind the panels.
AquariumStage? aquariumStageOf(BuildContext context) =>
    context.dependOnInheritedWidgetOfExactType<_StageScope>()?.stage;

// ---------------------------------------------------------------------------
// The scene
// ---------------------------------------------------------------------------

/// The homepage aquarium: one sequence of frames that builds up as [child],
/// a vertical scroll view driven by [controller], scrolls through the
/// [AquariumBeat]s inside it, and empties again on the way back up.
///
/// The aquarium stays put behind [child], filling the area, and ignores
/// pointers: every swipe and tap goes to the page.
/// [layered] (desktop): it covers the whole area. Otherwise (phones and
/// tablets) the whole tank shows across the screen a little way down, on the
/// charcoal backdrop (see [aquariumStageOf]).
///
/// The build follows the scroll through the keyframes the sections set (see
/// [aquariumKeyframes]), at an even pace of visible change. After a jump of
/// a few frames (a mouse wheel notch) it catches up over about a tenth of a
/// second instead of in one step; a long jump (back to the top) is direct.
///
/// With reduced motion the finished aquarium is shown, still.
class AquariumScene extends StatefulWidget {
  const AquariumScene({
    super.key,
    required this.controller,
    required this.layered,
    required this.child,
  });

  final ScrollController controller;
  final bool layered;
  final Widget child;

  @override
  State<AquariumScene> createState() => _AquariumSceneState();
}

class _AquariumSceneState extends State<AquariumScene>
    with SingleTickerProviderStateMixin {
  static final _pace = AquariumPace(aquariumFrameChange);

  /// One frame of the build, as progress.
  static final _frame = 1 / (aquariumFrameChange.length - 1);

  /// How quickly the tank catches up after a jump: it closes 63% of the gap
  /// in this time, so a wheel notch settles in about 0.1 s.
  static const _catchUpMs = 32.0;

  final _beats = <_AquariumBeatState>{};

  /// The progress shown, which follows [_target].
  final _progress = ValueNotifier<double>(0);

  /// The progress the scroll position asks for.
  double _target = 0;
  late final _ticker = createTicker(_tick);
  Duration? _lastTick;
  bool _still = false;
  List<AquariumKeyframe> _keyframes = const [];
  bool _measureScheduled = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onScroll);
    _scheduleMeasure();
  }

  @override
  void didUpdateWidget(AquariumScene old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_onScroll);
      widget.controller.addListener(_onScroll);
    }
    _scheduleMeasure();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onScroll);
    _ticker.dispose();
    _progress.dispose();
    super.dispose();
  }

  void _add(_AquariumBeatState beat) {
    _beats.add(beat);
    _scheduleMeasure();
  }

  void _remove(_AquariumBeatState beat) {
    _beats.remove(beat);
    _scheduleMeasure();
  }

  /// Section positions change when content loads, appears, or the window is
  /// resized: re-read them after that frame's layout.
  void _scheduleMeasure() {
    if (_measureScheduled) return;
    _measureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measureScheduled = false;
      if (mounted) _measure();
    });
  }

  void _measure() {
    final c = widget.controller;
    if (!c.hasClients || !c.position.hasContentDimensions) return;
    final p = c.position;
    _keyframes = aquariumKeyframes(
      [for (final b in _beats) ?b._placement(p.pixels)],
      viewport: p.viewportDimension,
      maxScroll: p.maxScrollExtent,
    );
    _onScroll();
  }

  void _onScroll() {
    final c = widget.controller;
    if (!c.hasClients) return;
    _target = aquariumProgressAt(_keyframes, c.position.pixels, pace: _pace);
    if (_trace) {
      // ignore: avoid_print
      print('aq s ${c.position.pixels.toStringAsFixed(1)} $_target');
    }
    final gap = (_target - _progress.value).abs();
    // Small steps (continuous scrolling) and long jumps go straight there.
    if (_still || gap <= 1.5 * _frame || gap > 0.25) {
      _ticker.stop();
      _progress.value = _target;
    } else if (!_ticker.isActive) {
      _lastTick = null;
      _ticker.start();
    }
  }

  void _tick(Duration now) {
    final ms = _lastTick == null
        ? 1000 / 60
        : (now - _lastTick!).inMicroseconds / 1000;
    _lastTick = now;
    // Evenly in visible change, so a busy stretch is not crossed in one step.
    final shown = _pace.toVisible(_progress.value);
    final target = _pace.toVisible(_target);
    var next = _pace.fromVisible(
      shown + (target - shown) * (1 - math.exp(-ms / _catchUpMs)),
    );
    if ((_target - next).abs() < _frame / 2) {
      next = _target;
      _ticker.stop();
    }
    _progress.value = next;
  }

  @override
  Widget build(BuildContext context) {
    final still = _still = reduceMotion(context);
    final scrolling = NotificationListener<Notification>(
      onNotification: (n) {
        // Only the page's own scroll view, not carousels inside it.
        if ((n is ScrollMetricsNotification && n.depth == 0) ||
            n is SizeChangedLayoutNotification) {
          _scheduleMeasure();
        }
        return false;
      },
      child: _SceneScope(state: this, child: widget.child),
    );

    // The same tree either way, so crossing the desktop width keeps the
    // scroll position.
    return LayoutBuilder(
      builder: (context, c) {
        final portrait = widget.layered ? null : _portraitLayout(c.biggest);
        return _StageScope(
          stage: portrait?.stage,
          child: Stack(
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: portrait == null
                      ? _FullView(progress: _progress, still: still)
                      : _PortraitView(
                          frame: portrait.frame,
                          progress: _progress,
                          still: still,
                        ),
                ),
              ),
              Positioned.fill(child: scrolling),
            ],
          ),
        );
      },
    );
  }
}

class _StageScope extends InheritedWidget {
  const _StageScope({required this.stage, required super.child});
  final AquariumStage? stage;

  @override
  bool updateShouldNotify(_StageScope old) => old.stage != stage;
}

class _SceneScope extends InheritedWidget {
  const _SceneScope({required this.state, required super.child});
  final _AquariumSceneState state;

  @override
  bool updateShouldNotify(_SceneScope old) => false;
}

/// Marks a homepage section: the aquarium reaches [progress] (0 to 1) of its
/// build as this section comes to the middle of the screen (see
/// [aquariumKeyframes]). A section with no height is skipped.
class AquariumBeat extends StatefulWidget {
  const AquariumBeat({super.key, required this.progress, required this.child});

  final double progress;
  final Widget child;

  @override
  State<AquariumBeat> createState() => _AquariumBeatState();
}

class _AquariumBeatState extends State<AquariumBeat> {
  _AquariumSceneState? _scene;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scene = context.getInheritedWidgetOfExactType<_SceneScope>()?.state;
    if (scene != _scene) {
      _scene?._remove(this);
      _scene = scene?.._add(this);
    }
  }

  @override
  void didUpdateWidget(AquariumBeat old) {
    super.didUpdateWidget(old);
    if (old.progress != widget.progress) _scene?._scheduleMeasure();
  }

  @override
  void dispose() {
    _scene?._remove(this);
    super.dispose();
  }

  /// This section's place in the scrolling content, or null before layout.
  AquariumBeatPlacement? _placement(double pixels) {
    final box = context.findRenderObject();
    final viewport = Scrollable.maybeOf(context)?.context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || viewport is! RenderBox) {
      return null;
    }
    final top = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
    return (
      top: top + pixels,
      height: box.size.height,
      progress: widget.progress,
    );
  }

  // Each section is its own focus group, so Tab finishes one section before
  // the next even where side panels sit level with each other.
  @override
  Widget build(BuildContext context) => SizeChangedLayoutNotifier(
    child: FocusTraversalGroup(child: widget.child),
  );
}

/// Desktop: the aquarium fills the area. Wide screens crop a little of the
/// empty backdrop above and below; narrower ones show the whole frame.
class _FullView extends StatelessWidget {
  const _FullView({required this.progress, required this.still});
  final ValueListenable<double> progress;
  final bool still;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      // Below about 1.3:1, covering would cut into the tank's glass.
      final cover = c.maxWidth / c.maxHeight >= 1.3;
      final player = _AquariumPlayer(
        progress: progress,
        still: still,
        fit: cover ? BoxFit.cover : BoxFit.contain,
        decodeWidth: c.maxWidth,
      );
      return ColoredBox(
        color: aquariumBackdropColor,
        child: cover ? player : _EdgeFaded(child: player),
      );
    },
  );
}

/// Phones and tablets: the frame at [frame] on the charcoal backdrop.
class _PortraitView extends StatelessWidget {
  const _PortraitView({
    required this.frame,
    required this.progress,
    required this.still,
  });
  final Rect frame;
  final ValueListenable<double> progress;
  final bool still;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: aquariumBackdropColor,
    child: Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        Positioned.fromRect(
          rect: frame,
          child: _EdgeFaded(
            vertical: true,
            child: _AquariumPlayer(
              progress: progress,
              still: still,
              fit: BoxFit.contain,
              decodeWidth: frame.width,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Fades the frame's vignetted sides into the backdrop colour, so no
/// rectangle shows around a letterboxed frame. (The stand ends 1.5% in.)
/// [vertical]: the top and bottom too, outside the tank.
class _EdgeFaded extends StatelessWidget {
  const _EdgeFaded({required this.child, this.vertical = false});
  final Widget child;
  final bool vertical;

  static const _clear = Color(0x00161719);

  @override
  Widget build(BuildContext context) {
    final sides = DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            aquariumBackdropColor,
            _clear,
            _clear,
            aquariumBackdropColor,
          ],
          stops: [0, 0.014, 0.986, 1],
        ),
      ),
      child: child,
    );
    if (!vertical) return sides;
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            aquariumBackdropColor,
            _clear,
            _clear,
            aquariumBackdropColor,
          ],
          stops: [0.08, _tankTop - 0.04, _tankBottom + 0.06, 0.97],
        ),
      ),
      child: sides,
    );
  }
}

/// Shows the frame for [progress], decoding the ones around it a few at a
/// time. Until the wanted frame is ready, the nearest decoded one stays up.
/// Only this widget rebuilds when the frame changes.
class _AquariumPlayer extends StatefulWidget {
  const _AquariumPlayer({
    required this.progress,
    required this.still,
    required this.fit,
    required this.decodeWidth,
  });

  final ValueListenable<double> progress;

  /// Reduced motion: only the finished aquarium.
  final bool still;
  final BoxFit fit;

  /// Logical width the frame is drawn at, to decode no larger than needed.
  final double decodeWidth;

  @override
  State<_AquariumPlayer> createState() => _AquariumPlayerState();
}

class _AquariumPlayerState extends State<_AquariumPlayer> {
  final _shown = ValueNotifier<int>(0);
  List<String> _frames = const [aquariumFirstFrame];
  int? _cacheWidth;
  int _wanted = 0;
  bool _forward = true;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    widget.progress.addListener(_onProgress);
    // ignore: avoid_print
    if (_trace) _shown.addListener(() => print('aq d ${_shown.value + 1}'));
    _readManifest();
  }

  Future<void> _readManifest() async {
    // Called from initState, where the widget cannot read MediaQuery yet.
    // Some bundles (tests) answer at once, and awaiting that would carry on
    // inside initState, so always yield first.
    await Future<void>.value();
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final frames = sortedAquariumFrames(manifest.listAssets());
    if (!mounted || frames.isEmpty) return;
    setState(() => _frames = frames);
    _onProgress();
    _loadAround();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateCacheWidth();
  }

  @override
  void didUpdateWidget(_AquariumPlayer old) {
    super.didUpdateWidget(old);
    if (old.progress != widget.progress) {
      old.progress.removeListener(_onProgress);
      widget.progress.addListener(_onProgress);
    }
    _updateCacheWidth();
    if (old.still != widget.still) _onProgress();
  }

  /// Decodes at the drawn size (in 256 px steps, at most the frames' own
  /// 1536), which keeps phones' memory use down.
  void _updateCacheWidth() {
    final px = widget.decodeWidth * MediaQuery.devicePixelRatioOf(context);
    final width = math.min(1536, (px / 256).ceil() * 256);
    if (width == _cacheWidth) return;
    final first = _cacheWidth == null;
    _cacheWidth = width;
    if (!first) WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  void _reload() {
    if (!mounted) return;
    _loadAround();
  }

  @override
  void dispose() {
    widget.progress.removeListener(_onProgress);
    _shown.dispose();
    super.dispose();
  }

  void _onProgress() {
    final progress = widget.still ? 1.0 : widget.progress.value;
    final index = aquariumFrameIndex(progress, _frames.length);
    if (index == _wanted) return;
    _forward = index > _wanted;
    _wanted = index;
    // ignore: avoid_print
    if (_trace) print('aq w ${index + 1}');
    _loadAround();
  }

  ImageProvider _image(int index) =>
      ResizeImage.resizeIfNeeded(_cacheWidth, null, AssetImage(_frames[index]));

  /// Loads the frames around the wanted one a few at a time, starting over
  /// when the visitor has moved on (a fast scroll or a jump goes straight to
  /// the new frame).
  Future<void> _loadAround() async {
    if (_loading) return;
    _loading = true;
    var settled = false;
    while (mounted && !settled) {
      final target = _wanted;
      final order = aquariumPrecacheOrder(
        target,
        _frames.length,
        forward: _forward,
        // A still picture needs only the one frame.
      ).take(widget.still ? 1 : _frames.length).toList();
      settled = true;
      for (var i = 0; i < order.length; i += _batch) {
        await Future.wait(order.skip(i).take(_batch).map(_load));
        if (!mounted || _wanted != target) {
          settled = false;
          break;
        }
      }
    }
    _loading = false;
  }

  /// Decodes one frame, and shows it if it is nearer the wanted one than what
  /// is on screen.
  Future<void> _load(int index) async {
    if (!mounted) return;
    var failed = false;
    await precacheImage(
      _image(index),
      context,
      onError: (_, _) => failed = true,
    );
    if (!mounted || failed || index >= _frames.length) return;
    if (index == _wanted ||
        (index - _wanted).abs() < (_shown.value - _wanted).abs()) {
      _shown.value = index;
    }
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: Semantics(
      image: true,
      label:
          'Background: an aquarium being set up with gravel, rocks, plants, '
          'water and fish',
      child: ValueListenableBuilder<int>(
        valueListenable: _shown,
        builder: (context, index, _) {
          // A still picture waits for the finished frame rather than
          // flashing the empty tank first.
          if (widget.still &&
              (_frames.length < 2 || index != _frames.length - 1)) {
            return const SizedBox.expand();
          }
          return Image(
            image: _image(index.clamp(0, _frames.length - 1)),
            fit: widget.fit,
            width: double.infinity,
            height: double.infinity,
            gaplessPlayback: true,
            excludeFromSemantics: true,
          );
        },
      ),
    ),
  );
}
