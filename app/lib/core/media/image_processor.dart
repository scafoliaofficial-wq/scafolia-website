import 'dart:typed_data';

import 'image_processor_stub.dart'
    if (dart.library.js_interop) 'image_processor_web.dart'
    as impl;

/// Maximum width/height of any stored image (blueprint section 6).
const int maxImageDimension = 1600;

/// WebP quality target, 0..1 (blueprint: ~80%).
const double webpQuality = 0.8;

class CompressedImage {
  const CompressedImage({
    required this.bytes,
    required this.mimeType,
    required this.width,
    required this.height,
  });

  final Uint8List bytes;

  /// `image/webp`, or `image/jpeg` when the browser cannot encode WebP.
  final String mimeType;
  final int width;
  final int height;
}

/// Downscales to [maxImageDimension] and re-encodes as WebP (~80%) in the
/// browser. Re-encoding through a canvas discards EXIF, GPS and camera metadata.
///
/// Web only: throws [UnsupportedError] on other platforms.
Future<CompressedImage> compressImage(
  Uint8List input, {
  String? inputMimeType,
  int maxDimension = maxImageDimension,
  double quality = webpQuality,
}) => impl.compressImage(
  input,
  inputMimeType: inputMimeType,
  maxDimension: maxDimension,
  quality: quality,
);
