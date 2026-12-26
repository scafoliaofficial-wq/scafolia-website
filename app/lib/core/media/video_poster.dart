import 'dart:typed_data';

import 'video_poster_stub.dart'
    if (dart.library.js_interop) 'video_poster_web.dart'
    as impl;

/// Takes a still picture (JPEG) from near the start of an MP4. Throws
/// `VideoValidationException` when the browser cannot play the video.
typedef VideoPosterFn = Future<Uint8List> Function(Uint8List mp4);

Future<Uint8List> captureVideoPoster(Uint8List mp4) =>
    impl.captureVideoPoster(mp4);
