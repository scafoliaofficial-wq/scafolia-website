import 'dart:typed_data';

import 'image_processor.dart';

Future<CompressedImage> compressImage(
  Uint8List input, {
  String? inputMimeType,
  required int maxDimension,
  required double quality,
}) => throw UnsupportedError('Image compression is only available on web.');
