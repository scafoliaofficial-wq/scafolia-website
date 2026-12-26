import 'dart:typed_data';

import 'file_picker.dart';
import 'image_validation.dart' show maxUploadBytes;
import 'media_repository.dart';
import 'video_poster.dart';

/// A problem with a chosen video, worded for the person who picked it.
class VideoValidationException implements Exception {
  const VideoValidationException(this.message);
  final String message;

  @override
  String toString() => message;
}

const unplayableVideo = VideoValidationException(
  'This browser cannot play that video. Please export it as a standard '
  'MP4 (H.264) and try again.',
);

/// Checks the name, size and type before the file is read into memory.
void validateVideoPick(PickedFile file) {
  if (file.sizeBytes <= 0) {
    throw const VideoValidationException(
      'That file is empty. Please choose another video.',
    );
  }
  final isMp4 = file.mimeType.isEmpty
      ? file.name.toLowerCase().endsWith('.mp4')
      : file.mimeType.toLowerCase() == 'video/mp4';
  if (!isMp4) {
    throw const VideoValidationException(
      'Unsupported file type. Please choose an MP4 video.',
    );
  }
  if (file.sizeBytes > maxUploadBytes) {
    final mb = (file.sizeBytes / (1024 * 1024)).toStringAsFixed(1);
    throw VideoValidationException(
      'That video is $mb MB. The limit is '
      '${maxUploadBytes ~/ (1024 * 1024)} MB. Try a shorter clip or 720p.',
    );
  }
}

/// Whether the data really is an MP4 (`ftyp` box first), whatever its name.
/// QuickTime (.mov) files have the same shape but do not play everywhere.
bool looksLikeMp4(Uint8List bytes) =>
    bytes.length >= 12 &&
    String.fromCharCodes(bytes.sublist(4, 8)) == 'ftyp' &&
    String.fromCharCodes(bytes.sublist(8, 12)) != 'qt  ';

enum VideoUploadStage { checking, cover, uploading }

/// Bucket paths of an uploaded video and its cover picture.
typedef UploadedVideo = ({String videoPath, String posterPath});

/// check -> read -> take a cover picture -> upload both to `public-media`.
Future<UploadedVideo> uploadVideo(
  PickedFile file, {
  required MediaRepository repository,
  required String folder,
  VideoPosterFn capturePoster = captureVideoPoster,
  void Function(VideoUploadStage stage)? onStage,
}) async {
  onStage?.call(VideoUploadStage.checking);
  validateVideoPick(file);
  final bytes = await file.readBytes();
  if (!looksLikeMp4(bytes)) {
    throw const VideoValidationException(
      'That file does not look like a valid MP4 video.',
    );
  }

  onStage?.call(VideoUploadStage.cover);
  final cover = await capturePoster(bytes);

  onStage?.call(VideoUploadStage.uploading);
  final poster = await repository.upload(
    bucket: MediaBucket.publicMedia,
    folder: folder,
    bytes: cover,
    mimeType: 'image/jpeg',
  );
  final video = await repository.upload(
    bucket: MediaBucket.publicMedia,
    folder: folder,
    bytes: bytes,
    mimeType: 'video/mp4',
  );
  return (videoPath: video.path, posterPath: poster.path);
}
