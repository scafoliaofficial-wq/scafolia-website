import 'dart:typed_data';

import 'file_picker.dart';
import 'image_processor.dart';
import 'image_validation.dart';
import 'media_repository.dart';

/// Steps the admin sees while an image is processed.
enum UploadStage { validating, reading, compressing, uploading }

typedef CompressFn = Future<CompressedImage> Function(
  Uint8List bytes, {
  String? inputMimeType,
});

/// pick -> validate -> read -> validate bytes -> compress -> upload.
///
/// Throws [ImageValidationException] with a friendly message for bad files.
/// Other errors (network, permission) propagate unchanged.
/// `onPreview` gets the finished picture just before it is sent.
class ImageUploadPipeline {
  ImageUploadPipeline({required this.repository, CompressFn? compress})
    : _compress = compress ?? _defaultCompress;

  final MediaRepository repository;
  final CompressFn _compress;

  static Future<CompressedImage> _defaultCompress(
    Uint8List bytes, {
    String? inputMimeType,
  }) => compressImage(bytes, inputMimeType: inputMimeType);

  Future<UploadedMedia> run(
    PickedFile file, {
    required MediaBucket bucket,
    required String folder,
    void Function(UploadStage stage)? onStage,
    void Function(Uint8List bytes)? onPreview,
  }) async {
    onStage?.call(UploadStage.validating);
    validateImagePick(
      fileName: file.name,
      sizeBytes: file.sizeBytes,
      mimeType: file.mimeType,
    );

    onStage?.call(UploadStage.reading);
    final raw = await file.readBytes();
    // Trust the file's contents, not its name.
    final realMime = validateImageBytes(raw);

    onStage?.call(UploadStage.compressing);
    final compressed = await _compress(raw, inputMimeType: realMime);

    onPreview?.call(compressed.bytes);
    onStage?.call(UploadStage.uploading);
    return repository.upload(
      bucket: bucket,
      folder: folder,
      bytes: compressed.bytes,
      mimeType: compressed.mimeType,
    );
  }
}
