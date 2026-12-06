// Real-browser check for the image compressor (MED-01).
// Compiled with `dart compile js` and run in headless Chrome by run_check.ps1.
// Writes "PASS ..." / "FAIL ..." lines into <pre id="result"> for the runner to read.
import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:goldfish_aquarium/core/media/image_processor.dart';
import 'package:web/web.dart' as web;

final lines = <String>[];

void check(String name, bool ok, [String detail = '']) => lines.add(
  '${ok ? 'PASS' : 'FAIL'} $name${detail.isEmpty ? '' : ' ($detail)'}',
);

/// Inserts a real EXIF APP1 segment right after the JPEG SOI marker, containing
/// a camera Make string, Orientation = 6 (rotate 90 deg) and a GPS latitude.
Uint8List withExif(Uint8List jpeg) {
  final tiff = BytesBuilder();
  void u16(int v) => tiff.add([v & 0xFF, (v >> 8) & 0xFF]);
  void u32(int v) =>
      tiff.add([v & 0xFF, (v >> 8) & 0xFF, (v >> 16) & 0xFF, (v >> 24) & 0xFF]);
  void entry(int tag, int type, int count, int value) {
    u16(tag);
    u16(type);
    u32(count);
    u32(value);
  }

  tiff.add([0x49, 0x49, 0x2A, 0x00]); // "II", 42
  u32(8); // IFD0 at offset 8
  // IFD0: 3 entries (8 + 2 + 36 + 4 = 50 -> Make string at 50, GPS IFD at 60)
  u16(3);
  entry(0x010F, 2, 10, 50); // Make = "SecretCam\0"
  entry(0x0112, 3, 1, 6); // Orientation = 6
  entry(0x8825, 4, 1, 60); // GPS IFD pointer
  u32(0); // no next IFD
  tiff.add('SecretCam'.codeUnits);
  tiff.addByte(0);
  // GPS IFD at 60: 2 entries (60 + 2 + 24 + 4 = 90 -> rationals at 90)
  u16(2);
  entry(0x0001, 2, 2, 0x4E); // GPSLatitudeRef = "N\0"
  entry(0x0002, 5, 3, 90); // GPSLatitude = 12 34 56
  u32(0);
  for (final v in [12, 34, 56]) {
    u32(v);
    u32(1);
  }

  final payload = BytesBuilder()
    ..add('Exif'.codeUnits)
    ..add([0, 0])
    ..add(tiff.toBytes());
  final len = payload.length + 2;
  final segment = [
    0xFF,
    0xE1,
    (len >> 8) & 0xFF,
    len & 0xFF,
    ...payload.toBytes(),
  ];
  return Uint8List.fromList([0xFF, 0xD8, ...segment, ...jpeg.sublist(2)]);
}

bool containsBytes(Uint8List haystack, List<int> needle) {
  outer:
  for (var i = 0; i <= haystack.length - needle.length; i++) {
    for (var j = 0; j < needle.length; j++) {
      if (haystack[i + j] != needle[j]) continue outer;
    }
    return true;
  }
  return false;
}

Future<Uint8List> makeJpeg(int w, int h) async {
  final canvas = web.HTMLCanvasElement()
    ..width = w
    ..height = h;
  final ctx = canvas.getContext('2d')! as web.CanvasRenderingContext2D;
  ctx.fillStyle = '#0284C7'.toJS;
  ctx.fillRect(0, 0, w, h);
  ctx.fillStyle = '#F59E0B'.toJS;
  ctx.fillRect(0, 0, w ~/ 2, h ~/ 2);
  final done = Completer<web.Blob?>();
  canvas.toBlob(
    ((web.Blob? b) => done.complete(b)).toJS,
    'image/jpeg',
    0.95.toJS,
  );
  final blob = (await done.future)!;
  return (await blob.arrayBuffer().toDart).toDart.asUint8List();
}

Future<Uint8List> makePng(int w, int h) async {
  final canvas = web.HTMLCanvasElement()
    ..width = w
    ..height = h;
  final ctx = canvas.getContext('2d')! as web.CanvasRenderingContext2D;
  final grad = ctx.createLinearGradient(0, 0, w.toDouble(), h.toDouble());
  grad.addColorStop(0, '#0284C7');
  grad.addColorStop(1, '#F59E0B');
  ctx.fillStyle = grad;
  ctx.fillRect(0, 0, w, h);
  for (var i = 0; i < 400; i++) {
    ctx.fillStyle = 'hsl(${(i * 37) % 360}, 70%, 50%)'.toJS;
    ctx.fillRect((i * 97 % w).toDouble(), (i * 53 % h).toDouble(), 40, 40);
  }
  final done = Completer<web.Blob?>();
  canvas.toBlob(((web.Blob? b) => done.complete(b)).toJS, 'image/png');
  final blob = (await done.future)!;
  return (await blob.arrayBuffer().toDart).toDart.asUint8List();
}

String ascii(Uint8List b, int s, int e) =>
    String.fromCharCodes(b.sublist(s, e));

Future<void> run() async {
  final big = await makePng(3200, 2000);
  final out = await compressImage(big, inputMimeType: 'image/png');
  check(
    'downsizes 3200x2000 to 1600x1000',
    out.width == 1600 && out.height == 1000,
    '${out.width}x${out.height}',
  );
  check('encodes WebP', out.mimeType == 'image/webp', out.mimeType);
  check(
    'has RIFF/WEBP container',
    ascii(out.bytes, 0, 4) == 'RIFF' && ascii(out.bytes, 8, 12) == 'WEBP',
  );
  check(
    'smaller than the PNG input',
    out.bytes.length < big.length,
    '${big.length} -> ${out.bytes.length} bytes',
  );

  final small = await makePng(400, 300);
  final s = await compressImage(small, inputMimeType: 'image/png');
  check('does not upscale 400x300', s.width == 400 && s.height == 300);

  final text = String.fromCharCodes(out.bytes);
  check(
    'no Exif/GPS markers',
    !text.contains('Exif') && !text.contains('EXIF') && !text.contains('GPS'),
  );

  // --- MED-02: a JPEG that really carries EXIF + GPS + camera make ---
  final tagged = withExif(await makeJpeg(300, 200));
  check(
    'fixture JPEG contains the EXIF block, camera make and GPS tag',
    containsBytes(tagged, 'Exif'.codeUnits) &&
        containsBytes(tagged, 'SecretCam'.codeUnits),
  );
  final stripped = await compressImage(tagged, inputMimeType: 'image/jpeg');
  check(
    'EXIF/GPS/camera make removed from output',
    !containsBytes(stripped.bytes, 'Exif'.codeUnits) &&
        !containsBytes(stripped.bytes, 'EXIF'.codeUnits) &&
        !containsBytes(stripped.bytes, 'SecretCam'.codeUnits) &&
        !containsBytes(stripped.bytes, 'XMP'.codeUnits),
  );
  check(
    'no EXIF/XMP chunk in the WebP container',
    stripped.mimeType == 'image/webp' &&
        !containsBytes(stripped.bytes, 'EXIF'.codeUnits) &&
        !containsBytes(stripped.bytes, 'XMP '.codeUnits),
  );
  // Orientation 6 means the pixels are stored sideways; the output must be
  // physically rotated (200x300) because the tag itself is deleted.
  check(
    'orientation applied before metadata is dropped (300x200 -> 200x300)',
    stripped.width == 200 && stripped.height == 300,
    '${stripped.width}x${stripped.height}',
  );

  final custom = await compressImage(
    await makePng(1000, 500),
    inputMimeType: 'image/png',
    maxDimension: 200,
  );
  check(
    'custom max dimension 200',
    custom.width == 200 && custom.height == 100,
  );

  var threw = false;
  try {
    await compressImage(
      Uint8List.fromList([1, 2, 3, 4]),
      inputMimeType: 'image/png',
    );
  } catch (_) {
    threw = true;
  }
  check('rejects non-image data', threw);
}

Future<void> main() async {
  try {
    await run();
  } catch (e, st) {
    lines.add('FAIL unexpected error: $e\n$st');
  }
  lines.add('DONE');
  final report = lines.join('\n');
  web.document.getElementById('result')?.textContent = report;
  // The runner (run_check.py) serves this page and waits for this POST.
  await web.window
      .fetch('/result'.toJS, web.RequestInit(method: 'POST', body: report.toJS))
      .toDart;
}
