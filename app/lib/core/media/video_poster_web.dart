import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'image_sizing.dart';
import 'video_upload.dart';

Future<Uint8List> captureVideoPoster(Uint8List mp4) async {
  final blob = web.Blob(
    [mp4.toJS].toJS,
    web.BlobPropertyBag(type: 'video/mp4'),
  );
  final url = web.URL.createObjectURL(blob);
  final video = web.HTMLVideoElement()
    ..muted = true
    ..playsInline = true
    ..preload = 'auto';

  // Completes on [event], or fails if the video errors or stalls.
  Future<void> next(String event) {
    final done = Completer<void>();
    video.addEventListener(
      event,
      ((web.Event _) {
        if (!done.isCompleted) done.complete();
      }).toJS,
    );
    video.addEventListener(
      'error',
      ((web.Event _) {
        if (!done.isCompleted) done.completeError(unplayableVideo);
      }).toJS,
    );
    return done.future.timeout(
      const Duration(seconds: 20),
      onTimeout: () => throw unplayableVideo,
    );
  }

  try {
    final loaded = next('loadeddata');
    video.src = url;
    await loaded;
    // No picture: sound only, or a format this browser cannot show.
    if (video.videoWidth == 0 || video.videoHeight == 0) throw unplayableVideo;

    // A moment in, because many videos fade in from black.
    if (video.duration.isFinite && video.duration > 0) {
      final seeked = next('seeked');
      video.currentTime = math.min(0.5, video.duration / 2);
      await seeked;
    }

    final size = fitWithin(video.videoWidth, video.videoHeight, 1280);
    final canvas = web.HTMLCanvasElement()
      ..width = size.width
      ..height = size.height;
    (canvas.getContext('2d') as web.CanvasRenderingContext2D).drawImage(
      video,
      0,
      0,
      size.width,
      size.height,
    );
    final result = Completer<web.Blob?>();
    canvas.toBlob(
      ((web.Blob? b) => result.complete(b)).toJS,
      'image/jpeg',
      0.85.toJS,
    );
    final jpeg = await result.future;
    if (jpeg == null) throw unplayableVideo;
    return (await jpeg.arrayBuffer().toDart).toDart.asUint8List();
  } finally {
    video.removeAttribute('src');
    video.load();
    web.URL.revokeObjectURL(url);
  }
}
