import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'image_processor.dart';
import 'image_sizing.dart';

Future<CompressedImage> compressImage(
  Uint8List input, {
  String? inputMimeType,
  required int maxDimension,
  required double quality,
}) async {
  final blob = web.Blob(
    [input.toJS].toJS,
    web.BlobPropertyBag(type: inputMimeType ?? ''),
  );

  // 'from-image' applies the EXIF rotation before we drop the metadata, so
  // phone photos are not stored sideways.
  final bitmap = await web.window
      .createImageBitmap(
        blob,
        web.ImageBitmapOptions(imageOrientation: 'from-image'),
      )
      .toDart;

  try {
    final size = fitWithin(bitmap.width, bitmap.height, maxDimension);

    Future<web.Blob?> encode(
      String mime,
      double q, {
      required bool whiteBackground,
    }) {
      final canvas = web.HTMLCanvasElement()
        ..width = size.width
        ..height = size.height;
      final ctx = canvas.getContext('2d')! as web.CanvasRenderingContext2D;
      ctx.imageSmoothingEnabled = true;
      ctx.imageSmoothingQuality = 'high';
      if (whiteBackground) {
        // JPEG has no alpha; avoid transparent PNG areas turning black.
        ctx.fillStyle = '#ffffff'.toJS;
        ctx.fillRect(0, 0, size.width, size.height);
      }
      ctx.drawImage(bitmap, 0, 0, size.width, size.height);

      final done = Completer<web.Blob?>();
      canvas.toBlob(((web.Blob? b) => done.complete(b)).toJS, mime, q.toJS);
      return done.future;
    }

    var mime = 'image/webp';
    var encoded = await encode(mime, quality, whiteBackground: false);

    // Browsers that cannot encode WebP silently return PNG instead.
    if (encoded == null || encoded.type != 'image/webp') {
      mime = 'image/jpeg';
      encoded = await encode(mime, 0.82, whiteBackground: true);
    }
    if (encoded == null) {
      throw StateError('The browser could not encode the image.');
    }

    final buffer = await encoded.arrayBuffer().toDart;
    return CompressedImage(
      bytes: buffer.toDart.asUint8List(),
      mimeType: mime,
      width: size.width,
      height: size.height,
    );
  } finally {
    bitmap.close();
  }
}
