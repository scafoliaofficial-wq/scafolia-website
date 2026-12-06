// MED-07: measures ImageProcessor output size on 3 photo-like samples.
// Not a pass/fail check beyond "output is smaller"; the numbers go in docs/media.md.
// Run: python -I app/tool/browser_check/run_check.py size_report
import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:goldfish_aquarium/core/media/image_processor.dart';
import 'package:web/web.dart' as web;

final lines = <String>[];

/// Photo-like JPEG: smooth gradients, soft blobs and per-pixel sensor noise
/// (noise is what makes real camera JPEGs large). Deterministic.
Future<Uint8List> makePhoto(int w, int h, int seed, double quality) async {
  final canvas = web.HTMLCanvasElement()
    ..width = w
    ..height = h;
  final ctx = canvas.getContext('2d')! as web.CanvasRenderingContext2D;
  final g = ctx.createLinearGradient(0, 0, 0, h.toDouble());
  g.addColorStop(0, '#0b4f6c');
  g.addColorStop(1, '#d9822b');
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, w, h);
  var s = seed;
  int next() {
    s = (s * 1103515245 + 12345) & 0x7fffffff;
    return s;
  }

  for (var i = 0; i < 60; i++) {
    final r = 40 + next() % (w ~/ 6);
    final x = (next() % w).toDouble(), y = (next() % h).toDouble();
    final rg = ctx.createRadialGradient(x, y, 0, x, y, r.toDouble());
    rg.addColorStop(0, 'hsla(${next() % 360}, 70%, 55%, 0.7)');
    rg.addColorStop(1, 'hsla(${next() % 360}, 70%, 55%, 0)');
    ctx.fillStyle = rg;
    ctx.fillRect(x - r, y - r, r * 2.0, r * 2.0);
  }
  final img = ctx.getImageData(0, 0, w, h);
  final d = img.data.toDart;
  for (var i = 0; i < d.length; i += 4) {
    final n = (next() >> 8) % 25 - 12;
    d[i] += n;
    d[i + 1] += n;
    d[i + 2] += n;
  }
  ctx.putImageData(img, 0, 0);
  final done = Completer<web.Blob?>();
  canvas.toBlob(
    ((web.Blob? b) => done.complete(b)).toJS,
    'image/jpeg',
    quality.toJS,
  );
  final blob = (await done.future)!;
  return (await blob.arrayBuffer().toDart).toDart.asUint8List();
}

String kb(int b) => '${(b / 1024).toStringAsFixed(0)} KB';

Future<void> main() async {
  try {
    final samples = <(String, int, int, int, double)>[
      ('Phone landscape 12MP', 4032, 3024, 1, 0.92),
      ('DSLR landscape 6MP', 3000, 2000, 2, 0.95),
      ('Phone portrait 2MP', 1200, 1600, 3, 0.90),
    ];
    lines.add('| Sample | Input | Input size | Output | Output size | Saved |');
    lines.add('|---|---|---|---|---|---|');
    for (final (name, w, h, seed, q) in samples) {
      final input = await makePhoto(w, h, seed, q);
      final out = await compressImage(input, inputMimeType: 'image/jpeg');
      final saved = (100 - out.bytes.length * 100 / input.length)
          .toStringAsFixed(0);
      lines.add(
        '| $name | ${w}x$h | ${kb(input.length)} | '
        '${out.width}x${out.height} ${out.mimeType} | ${kb(out.bytes.length)} | $saved% |',
      );
    }
  } catch (e, st) {
    lines.add('FAIL unexpected error: $e\n$st');
  }
  lines.add('DONE');
  final report = lines.join('\n');
  web.document.getElementById('result')?.textContent = report;
  await web.window
      .fetch('/result'.toJS, web.RequestInit(method: 'POST', body: report.toJS))
      .toDart;
}
