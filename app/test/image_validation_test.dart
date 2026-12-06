import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/core/media/image_validation.dart';

Matcher failsWith(String fragment) => throwsA(
  isA<ImageValidationException>().having(
    (e) => e.message,
    'message',
    contains(fragment),
  ),
);

void main() {
  group('validateImagePick', () {
    test('accepts supported types by MIME', () {
      expect(
        validateImagePick(
          fileName: 'a.jpg',
          sizeBytes: 1000,
          mimeType: 'image/jpeg',
        ),
        'image/jpeg',
      );
      expect(
        validateImagePick(
          fileName: 'a.png',
          sizeBytes: 1000,
          mimeType: 'image/png',
        ),
        'image/png',
      );
      expect(
        validateImagePick(
          fileName: 'a.webp',
          sizeBytes: 1000,
          mimeType: 'image/webp',
        ),
        'image/webp',
      );
    });

    test('falls back to the extension when MIME is missing, any case', () {
      expect(
        validateImagePick(fileName: 'TANK.JPG', sizeBytes: 1000),
        'image/jpeg',
      );
      expect(
        validateImagePick(fileName: 'tank.jpeg', sizeBytes: 1000, mimeType: ''),
        'image/jpeg',
      );
      expect(
        validateImagePick(fileName: 'my.tank.png', sizeBytes: 1000),
        'image/png',
      );
    });

    test('accepts exactly 25 MB, rejects one byte more', () {
      expect(
        validateImagePick(fileName: 'a.jpg', sizeBytes: maxUploadBytes),
        'image/jpeg',
      );
      expect(
        () =>
            validateImagePick(fileName: 'a.jpg', sizeBytes: maxUploadBytes + 1),
        failsWith('25 MB'),
      );
    });

    test('size message shows the actual size', () {
      expect(
        () => validateImagePick(fileName: 'a.jpg', sizeBytes: 30 * 1024 * 1024),
        failsWith('30.0 MB'),
      );
    });

    test('rejects empty files', () {
      expect(
        () => validateImagePick(fileName: 'a.jpg', sizeBytes: 0),
        failsWith('empty'),
      );
    });

    test('rejects non-image types with a friendly message', () {
      expect(
        () => validateImagePick(
          fileName: 'doc.pdf',
          sizeBytes: 100,
          mimeType: 'application/pdf',
        ),
        failsWith('JPEG, PNG or WebP'),
      );
      expect(
        () => validateImagePick(fileName: 'noext', sizeBytes: 100),
        failsWith('Unsupported'),
      );
      expect(
        () => validateImagePick(
          fileName: 'anim.gif',
          sizeBytes: 100,
          mimeType: 'image/gif',
        ),
        failsWith('Unsupported'),
      );
    });

    test('explains HEIC specifically', () {
      expect(
        () => validateImagePick(
          fileName: 'IMG_1.HEIC',
          sizeBytes: 100,
          mimeType: 'image/heic',
        ),
        failsWith('HEIC'),
      );
      expect(
        () => validateImagePick(fileName: 'IMG_1.heif', sizeBytes: 100),
        failsWith('HEIC'),
      );
    });

    test('a wrong MIME does not hide a good extension, and vice versa', () {
      expect(
        validateImagePick(
          fileName: 'a.png',
          sizeBytes: 100,
          mimeType: 'application/octet-stream',
        ),
        'image/png',
      );
      expect(
        () => validateImagePick(
          fileName: 'a.exe',
          sizeBytes: 100,
          mimeType: 'application/x-msdownload',
        ),
        failsWith('Unsupported'),
      );
    });
  });

  group('sniffImageMime / validateImageBytes', () {
    final jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0, 0x10]);
    final png = Uint8List.fromList([
      0x89,
      0x50,
      0x4E,
      0x47,
      0x0D,
      0x0A,
      0x1A,
      0x0A,
      0,
    ]);
    final webp = Uint8List.fromList([
      ...'RIFF'.codeUnits,
      1,
      2,
      3,
      4,
      ...'WEBP'.codeUnits,
      0,
    ]);

    test('detects each supported format', () {
      expect(sniffImageMime(jpeg), 'image/jpeg');
      expect(sniffImageMime(png), 'image/png');
      expect(sniffImageMime(webp), 'image/webp');
    });

    test('RIFF that is not WebP (e.g. WAV) is rejected', () {
      final wav = Uint8List.fromList([
        ...'RIFF'.codeUnits,
        1,
        2,
        3,
        4,
        ...'WAVE'.codeUnits,
      ]);
      expect(sniffImageMime(wav), isNull);
    });

    test('too-short or unknown data is rejected', () {
      expect(sniffImageMime(Uint8List(0)), isNull);
      expect(sniffImageMime(Uint8List.fromList([0xFF, 0xD8])), isNull);
      expect(sniffImageMime(Uint8List.fromList('%PDF-1.7'.codeUnits)), isNull);
    });

    test('validateImageBytes returns the real type or a friendly error', () {
      expect(validateImageBytes(png), 'image/png');
      expect(
        () => validateImageBytes(Uint8List.fromList('MZ....'.codeUnits)),
        failsWith('valid JPEG, PNG or WebP'),
      );
    });
  });
}
