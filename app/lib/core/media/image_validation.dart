import 'dart:typed_data';

/// Largest raw upload accepted before compression (blueprint: up to 25MB).
const int maxUploadBytes = 25 * 1024 * 1024;

const _allowedMimeTypes = {'image/jpeg', 'image/png', 'image/webp'};

const _extensionToMime = {
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
  'webp': 'image/webp',
};

/// A problem with a chosen image, worded for the person who picked it.
class ImageValidationException implements Exception {
  const ImageValidationException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Checks what the file picker tells us, before reading the file into memory:
/// not empty, within [maxUploadBytes], and of a supported type.
///
/// Returns the normalized MIME type. Falls back to the file extension when the
/// browser reports no MIME type.
String validateImagePick({
  required String fileName,
  required int sizeBytes,
  String? mimeType,
}) {
  if (sizeBytes <= 0) {
    throw const ImageValidationException(
      'That file is empty. Please choose another image.',
    );
  }
  if (sizeBytes > maxUploadBytes) {
    final mb = (sizeBytes / (1024 * 1024)).toStringAsFixed(1);
    throw ImageValidationException(
      'That image is $mb MB. The limit is ${maxUploadBytes ~/ (1024 * 1024)} MB.',
    );
  }

  final ext = fileName.contains('.')
      ? fileName.split('.').last.toLowerCase()
      : '';
  final declared = (mimeType ?? '').toLowerCase();

  if (declared == 'image/heic' ||
      declared == 'image/heif' ||
      ext == 'heic' ||
      ext == 'heif') {
    throw const ImageValidationException(
      'HEIC photos are not supported. Please export it as JPEG or PNG and try again.',
    );
  }

  final mime = _allowedMimeTypes.contains(declared)
      ? declared
      : _extensionToMime[ext];
  if (mime == null) {
    throw const ImageValidationException(
      'Unsupported file type. Please choose a JPEG, PNG or WebP image.',
    );
  }
  return mime;
}

/// Detects the real type from the first bytes, ignoring the file name.
/// Returns null when the data is not a supported image.
String? sniffImageMime(Uint8List bytes) {
  if (bytes.length >= 3 &&
      bytes[0] == 0xFF &&
      bytes[1] == 0xD8 &&
      bytes[2] == 0xFF) {
    return 'image/jpeg';
  }
  if (bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47 &&
      bytes[4] == 0x0D &&
      bytes[5] == 0x0A &&
      bytes[6] == 0x1A &&
      bytes[7] == 0x0A) {
    return 'image/png';
  }
  if (bytes.length >= 12 &&
      String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
      String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP') {
    return 'image/webp';
  }
  return null;
}

/// Checks the loaded bytes really are a supported image (a renamed .exe or
/// .pdf fails here even if its name ends in .jpg). Returns the true MIME type.
String validateImageBytes(Uint8List bytes) {
  final mime = sniffImageMime(bytes);
  if (mime == null) {
    throw const ImageValidationException(
      'That file does not look like a valid JPEG, PNG or WebP image.',
    );
  }
  return mime;
}
