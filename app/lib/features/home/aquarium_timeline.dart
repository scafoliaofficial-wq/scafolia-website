import 'dart:math' as math;

// The scroll-to-frame logic of the homepage aquarium, free of Flutter so it
// can be checked on its own. Used by aquarium_backdrop.dart.

/// Folder holding the numbered animation frames (declared in pubspec.yaml).
const aquariumFrameDir = 'assets/aquarium/';

/// Frames kept ready ahead of the current one (in the direction of travel)
/// and behind it.
const _ahead = 8;
const _behind = 3;

/// The frame files among [assets], ordered by the number in their name (so
/// frame 2 comes before frame 10, with or without zero padding).
List<String> sortedAquariumFrames(Iterable<String> assets) {
  final number = RegExp(r'(\d+)\.\w+$');
  final frames = <(int, String)>[
    for (final path in assets)
      if (path.startsWith(aquariumFrameDir))
        if (number.firstMatch(path) case final match?)
          (int.parse(match[1]!), path),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final f in frames) f.$2];
}

/// Frames to have ready around [index], most urgent first: the frame itself,
/// then those in the direction of travel, then a few behind.
List<int> aquariumPrecacheOrder(int index, int count, {bool forward = true}) {
  final step = forward ? 1 : -1;
  return [
    index,
    for (var i = 1; i <= _ahead; i++) index + step * i,
    for (var i = 1; i <= _behind; i++) index - step * i,
  ].where((i) => i >= 0 && i < count).toList();
}

// ---------------------------------------------------------------------------
// Scroll position -> build progress
// ---------------------------------------------------------------------------

/// A point on the scroll-to-progress curve: at scroll [offset] the build is
/// [progress] (0 = empty tank, 1 = finished) of the way through.
typedef AquariumKeyframe = ({double offset, double progress});

/// Where a section sits in the scrolling content ([top] and [height], in
/// pixels) and the build [progress] it stands for.
typedef AquariumBeatPlacement = ({double top, double height, double progress});

/// A section holds its stage while it fills the reading area: from when its
/// top reaches this share of the screen ...
const _holdFrom = 0.2;

/// ... until its bottom rises to this share.
const _holdTo = 0.8;

/// The scroll-to-progress curve through the sections that are on the page.
///
/// While a section fills the screen from [_holdFrom] to [_holdTo] of the way
/// down, the tank holds at that section's stage, so it is still while the
/// section is read; between sections it builds. A section too short to fill
/// that area takes effect as it passes the middle of the screen.
///
/// Sections with no height (optional ones with nothing to show) are left out,
/// so the build runs straight on to the next one. A section the page cannot
/// scroll far enough to reach takes effect at the end of the scroll; if that
/// collides with earlier sections, the later section wins, so the finished
/// tank is always reached.
List<AquariumKeyframe> aquariumKeyframes(
  Iterable<AquariumBeatPlacement> beats, {
  required double viewport,
  required double maxScroll,
}) {
  final shown = beats.where((b) => b.height > 0).toList()
    ..sort((a, b) => a.progress.compareTo(b.progress));
  final points = <AquariumKeyframe>[];
  void add(double offset, double progress) {
    final at = offset.clamp(0.0, math.max(0.0, maxScroll)).toDouble();
    if (points.isNotEmpty &&
        points.last.offset >= at &&
        points.last.progress == progress) {
      return; // a hold squeezed to a point
    }
    while (points.isNotEmpty && points.last.offset >= at) {
      points.removeLast();
    }
    points.add((offset: at, progress: progress));
  }

  for (final b in shown) {
    final from = b.top - viewport * _holdFrom;
    final to = b.top + b.height - viewport * _holdTo;
    if (to > from) {
      add(from, b.progress);
      add(to, b.progress);
    } else {
      add(b.top + b.height / 2 - viewport / 2, b.progress);
    }
  }
  return points;
}

/// Build progress at scroll [offset], following [keyframes]. Between two
/// keyframes the build moves at an even [pace] of visible change, so runs of
/// identical frames pass in a moment and busy stretches are spread out.
/// Without [pace], frames are spaced evenly.
double aquariumProgressAt(
  List<AquariumKeyframe> keyframes,
  double offset, {
  AquariumPace? pace,
}) {
  if (keyframes.isEmpty) return 0;
  if (offset <= keyframes.first.offset) return keyframes.first.progress;
  for (var i = 1; i < keyframes.length; i++) {
    final b = keyframes[i];
    if (offset <= b.offset) {
      final a = keyframes[i - 1];
      final t = (offset - a.offset) / (b.offset - a.offset);
      if (pace == null) return a.progress + (b.progress - a.progress) * t;
      final from = pace.toVisible(a.progress);
      return pace.fromVisible(from + (pace.toVisible(b.progress) - from) * t);
    }
  }
  return keyframes.last.progress;
}

/// Converts build progress (spaced by frame) to and from visible progress
/// (spaced by how much the picture changes), given how much each frame
/// differs from the one before. Every frame counts for a little, so the
/// conversion has an inverse even across identical frames.
class AquariumPace {
  AquariumPace(List<double> change) : _sum = _cumulative(change);

  final List<double> _sum;

  static List<double> _cumulative(List<double> change) {
    final sum = <double>[0];
    for (var i = 1; i < change.length; i++) {
      sum.add(sum.last + change[i] + 0.02);
    }
    return sum;
  }

  double toVisible(double progress) {
    if (_sum.length < 2) return progress;
    final x = progress.clamp(0.0, 1.0) * (_sum.length - 1);
    final i = math.min(x.floor(), _sum.length - 2);
    return _sum[i] + (_sum[i + 1] - _sum[i]) * (x - i);
  }

  double fromVisible(double visible) {
    if (_sum.length < 2) return visible;
    final v = visible.clamp(0.0, _sum.last);
    var lo = 0, hi = _sum.length - 1;
    while (hi - lo > 1) {
      final mid = (lo + hi) ~/ 2;
      if (_sum[mid] <= v) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    final x = lo + (v - _sum[lo]) / (_sum[hi] - _sum[lo]);
    return x / (_sum.length - 1);
  }
}

/// How much each of the 181 frames in assets/aquarium/ differs from the one
/// before: the mean difference in brightness (0-255) between the two, at
/// 384 x 256. Runs of zeros are frames that repeat the one before (frames
/// 2-20 and 164-181, for instance); frames 38-53, where the rocks go in,
/// change the most. Measure again if the frames are replaced.
const aquariumFrameChange = <double>[
  0.00,
  0.26,
  0.00,
  0.00,
  0.00,
  0.00,
  0.00,
  0.00,
  0.00,
  0.00,
  0.00,
  0.00,
  0.00,
  0.00,
  0.00,
  0.00,
  0.00,
  0.00,
  0.00,
  0.00,
  0.02,
  0.18,
  0.45,
  0.59,
  0.72,
  0.89,
  0.97,
  0.94,
  0.70,
  0.54,
  0.33,
  0.19,
  0.10,
  0.04,
  0.11,
  0.02,
  0.03,
  0.41,
  1.01,
  1.99,
  3.32,
  4.37,
  5.01,
  5.26,
  5.80,
  6.27,
  6.25,
  5.63,
  4.23,
  3.66,
  3.13,
  2.50,
  1.72,
  1.40,
  0.71,
  0.23,
  0.09,
  0.03,
  0.11,
  0.21,
  0.38,
  0.47,
  0.66,
  0.76,
  1.00,
  1.09,
  1.17,
  1.23,
  1.14,
  1.10,
  0.96,
  0.91,
  0.78,
  0.65,
  0.49,
  0.37,
  0.27,
  0.19,
  0.14,
  0.14,
  0.09,
  0.05,
  0.01,
  0.64,
  0.69,
  0.79,
  0.76,
  0.80,
  0.80,
  0.79,
  0.83,
  0.81,
  0.81,
  0.82,
  0.86,
  0.86,
  0.87,
  0.90,
  0.91,
  0.94,
  0.95,
  0.95,
  0.94,
  0.94,
  0.97,
  0.90,
  0.92,
  0.92,
  0.92,
  0.92,
  0.90,
  0.92,
  0.89,
  0.95,
  0.91,
  0.89,
  0.91,
  0.92,
  0.92,
  0.91,
  0.92,
  0.90,
  0.93,
  0.92,
  0.90,
  0.91,
  0.91,
  0.90,
  0.92,
  0.93,
  0.94,
  0.90,
  0.90,
  0.92,
  0.90,
  0.91,
  0.92,
  0.93,
  0.93,
  0.91,
  0.94,
  0.92,
  0.97,
  0.82,
  0.64,
  0.38,
  0.11,
  0.01,
  0.03,
  0.08,
  0.16,
  0.22,
  0.27,
  0.28,
  0.35,
  0.37,
  0.39,
  0.34,
  0.32,
  0.32,
  0.28,
  0.21,
  0.16,
  0.15,
  0.11,
  0.07,
  0.05,
  0.04,
  0.07,
  0.02,
  0.00,
  0.00,
  0.00,
  0.04,
  0.00,
  0.00,
  0.00,
  0.00,
  0.00,
  0.00,
  0.00,
];

/// Frame shown at [progress] (0 to 1) of the build.
int aquariumFrameIndex(double progress, int count) =>
    count < 2 ? 0 : (progress.clamp(0.0, 1.0) * (count - 1)).round();
