import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/home/aquarium_timeline.dart';

AquariumBeatPlacement beat(double top, double height, double progress) =>
    (top: top, height: height, progress: progress);

void main() {
  test('frames are ordered by number, and other assets ignored', () {
    expect(
      sortedAquariumFrames([
        'assets/aquarium/f-10.jpg',
        'assets/fonts/font-1.ttf',
        'assets/aquarium/f-2.jpg',
        'assets/aquarium/f-1.jpg',
      ]),
      [
        'assets/aquarium/f-1.jpg',
        'assets/aquarium/f-2.jpg',
        'assets/aquarium/f-10.jpg',
      ],
    );
  });

  test('progress maps to a frame, clamped at both ends', () {
    expect(aquariumFrameIndex(-1, 181), 0);
    expect(aquariumFrameIndex(0.5, 181), 90);
    expect(aquariumFrameIndex(2, 181), 180);
    expect(aquariumFrameIndex(0.5, 1), 0);
  });

  test('precaching looks mostly in the direction of travel', () {
    expect(aquariumPrecacheOrder(0, 181).take(3), [0, 1, 2]);
    expect(aquariumPrecacheOrder(90, 181, forward: false).take(3), [
      90,
      89,
      88,
    ]);
    expect(aquariumPrecacheOrder(180, 181), [180, 179, 178, 177]);
  });

  group('keyframes', () {
    // A 1000 px screen. A section holds its stage from when its top is 200
    // px down the screen until its bottom is 800 px down; the build plays in
    // between.
    test('each section holds its stage while it fills the screen', () {
      final k = aquariumKeyframes(
        [beat(0, 1000, 0), beat(1000, 1000, 0.5), beat(2000, 1000, 1)],
        viewport: 1000,
        maxScroll: 2000,
      );
      expect(k.map((p) => p.offset), [0, 200, 800, 1200, 1800, 2000]);
      expect(aquariumProgressAt(k, 100), 0);
      expect(aquariumProgressAt(k, 500), 0.25);
      expect(aquariumProgressAt(k, 1000), 0.5);
      expect(aquariumProgressAt(k, 1900), 1);
    });

    test('a short section takes effect as it passes the middle', () {
      final k = aquariumKeyframes(
        [beat(0, 1000, 0), beat(2000, 200, 1)],
        viewport: 1000,
        maxScroll: 3000,
      );
      expect(k.last.offset, 2000 + 100 - 500);
    });

    test('an empty section is skipped and the build runs on', () {
      final k = aquariumKeyframes(
        [beat(0, 1000, 0), beat(1000, 0, 0.5), beat(1000, 1000, 1)],
        viewport: 1000,
        maxScroll: 2000,
      );
      expect(k.map((p) => p.progress), [0, 0, 1, 1]);
      expect(aquariumProgressAt(k, 500), 0.5);
    });

    test('the finish is reached even when the page cannot centre it', () {
      final k = aquariumKeyframes(
        [beat(0, 1000, 0), beat(1000, 800, 0.9), beat(1800, 600, 1)],
        viewport: 1000,
        maxScroll: 1400,
      );
      expect(k.last, (offset: 1400.0, progress: 1.0));
      expect(aquariumProgressAt(k, 1400), 1);
    });

    test('scrolling back up retraces the same curve', () {
      final pace = AquariumPace(aquariumFrameChange);
      final k = aquariumKeyframes(
        [beat(0, 1000, 0), beat(1500, 1000, 0.6), beat(3000, 1000, 1)],
        viewport: 1000,
        maxScroll: 4000,
      );
      final down = [
        for (var y = 0.0; y <= 3000; y += 50)
          aquariumProgressAt(k, y, pace: pace),
      ];
      final up = [
        for (var y = 3000.0; y >= 0; y -= 50)
          aquariumProgressAt(k, y, pace: pace),
      ];
      expect(up.reversed, down);
      for (var i = 1; i < down.length; i++) {
        expect(down[i], greaterThanOrEqualTo(down[i - 1]));
      }
    });
  });

  group('pace', () {
    test('converts to visible progress and back', () {
      final pace = AquariumPace(aquariumFrameChange);
      for (var p = 0.0; p <= 1; p += 0.05) {
        expect((pace.fromVisible(pace.toVisible(p)) - p).abs() < 1e-9, true);
      }
    });

    test('there is one entry per frame', () {
      expect(aquariumFrameChange.length, 181);
    });

    test('identical frames pass quickly and busy ones are spread out', () {
      // Frames 2-4 repeat frame 1's successor; frame 5 changes a lot.
      final pace = AquariumPace([0, 1, 0, 0, 0, 8]);
      final k = <AquariumKeyframe>[
        (offset: 0, progress: 0),
        (offset: 1000, progress: 1),
      ];
      var repeated = 0, last = 0;
      for (var y = 0.0; y <= 1000; y += 1) {
        final f = aquariumFrameIndex(aquariumProgressAt(k, y, pace: pace), 6);
        if (f == 2 || f == 3) repeated++;
        if (f == 5) last++;
      }
      // Evenly spaced, frames 2 and 3 would take 400 px. (Frame 4 shows
      // until halfway into the big change, as the nearest frame.)
      expect(repeated < 100, true);
      expect(last > 400, true);
    });
  });
}
