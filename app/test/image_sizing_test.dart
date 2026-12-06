import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/core/media/image_processor.dart';
import 'package:goldfish_aquarium/core/media/image_sizing.dart';

void main() {
  group('fitWithin', () {
    test('leaves small images unchanged (never upscales)', () {
      expect(fitWithin(800, 600, 1600), const ImageSize(800, 600));
      expect(fitWithin(1600, 1600, 1600), const ImageSize(1600, 1600));
    });

    test('scales landscape by width, keeping aspect ratio', () {
      expect(fitWithin(6000, 4000, 1600), const ImageSize(1600, 1067));
    });

    test('scales portrait by height', () {
      expect(fitWithin(3000, 4000, 1600), const ImageSize(1200, 1600));
    });

    test('square image', () {
      expect(fitWithin(4000, 4000, 1600), const ImageSize(1600, 1600));
    });

    test('extreme panorama keeps at least 1px on the short side', () {
      final s = fitWithin(20000, 5, 1600);
      expect(s.width, 1600);
      expect(s.height, 1);
    });

    test('rejects invalid input', () {
      expect(() => fitWithin(0, 100, 1600), throwsArgumentError);
      expect(() => fitWithin(100, -1, 1600), throwsArgumentError);
      expect(() => fitWithin(100, 100, 0), throwsArgumentError);
    });
  });

  test('extensionForMime', () {
    expect(extensionForMime('image/webp'), 'webp');
    expect(extensionForMime('image/jpeg'), 'jpg');
    expect(() => extensionForMime('image/gif'), throwsArgumentError);
  });

  test('defaults match the blueprint (1600px, 80%)', () {
    expect(maxImageDimension, 1600);
    expect(webpQuality, 0.8);
  });

  test('compressImage is web-only and says so on other platforms', () {
    expect(() => compressImage(Uint8List(0)), throwsUnsupportedError);
  });
}
