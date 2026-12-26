import 'dart:typed_data';

import 'file_picker_stub.dart'
    if (dart.library.js_interop) 'file_picker_web.dart'
    as impl;

/// A file chosen by the user. The bytes are read lazily so oversized or
/// unsupported files can be rejected from name/size/type alone.
class PickedFile {
  const PickedFile({
    required this.name,
    required this.sizeBytes,
    required this.mimeType,
    required this.readBytes,
  });

  final String name;
  final int sizeBytes;

  /// Browser-reported MIME type; may be empty.
  final String mimeType;
  final Future<Uint8List> Function() readBytes;
}

/// Opens the browser's file dialog for images. Returns null if cancelled.
///
/// Web only: throws [UnsupportedError] on other platforms.
typedef ImagePickerFn = Future<PickedFile?> Function();

Future<PickedFile?> pickImageFile() => impl.pickImageFile();

/// Opens the browser's file dialog for MP4 videos. Returns null if cancelled.
Future<PickedFile?> pickVideoFile() => impl.pickVideoFile();
