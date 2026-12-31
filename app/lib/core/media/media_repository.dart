import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../supabase_client.dart';
import 'image_sizing.dart';
import 'recent_uploads.dart';

/// Buckets created in the security migration (public read, admin write).
enum MediaBucket {
  publicMedia('public-media'),
  cmsMedia('cms-media');

  const MediaBucket(this.id);
  final String id;
}

/// One year, in seconds. Safe because filenames are content hashes: changed
/// content always gets a new URL, so a cached file never goes stale.
const int immutableCacheSeconds = 31536000;

class UploadedMedia {
  const UploadedMedia({
    required this.bucket,
    required this.path,
    required this.url,
  });

  final MediaBucket bucket;

  /// Path inside the bucket, e.g. `items/3f2a9c1d7b8e4a60.webp`.
  final String path;

  /// Public CDN URL.
  final String url;
}

/// The storage calls the repository needs. Faked in tests.
abstract class StorageBackend {
  Future<void> upload({
    required String bucket,
    required String path,
    required Uint8List bytes,
    required String contentType,
    required int cacheSeconds,
  });

  String publicUrl(String bucket, String path);
}

class SupabaseStorageBackend implements StorageBackend {
  SupabaseStorageBackend(this._client);
  final SupabaseClient _client;

  @override
  Future<void> upload({
    required String bucket,
    required String path,
    required Uint8List bytes,
    required String contentType,
    required int cacheSeconds,
  }) async {
    await _client.storage
        .from(bucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            contentType: contentType,
            cacheControl: '$cacheSeconds',
            // Same bytes -> same path, so re-uploading identical content is a no-op.
            upsert: true,
          ),
        );
  }

  @override
  String publicUrl(String bucket, String path) =>
      _client.storage.from(bucket).getPublicUrl(path);
}

final _folderPattern = RegExp(r'^[a-z0-9][a-z0-9_-]*(/[a-z0-9][a-z0-9_-]*)*$');

class MediaRepository {
  MediaRepository(this._backend);
  final StorageBackend _backend;

  /// Content-addressed object path: `<folder>/<first 16 hex of SHA-256>.<ext>`.
  static String pathFor(String folder, Uint8List bytes, String mimeType) {
    if (!_folderPattern.hasMatch(folder)) {
      throw ArgumentError.value(
        folder,
        'folder',
        'use lowercase letters, digits, - and _',
      );
    }
    final hash = sha256.convert(bytes).toString().substring(0, 16);
    return '$folder/$hash.${extensionForMime(mimeType)}';
  }

  /// Uploads [bytes] (a compressed image, or a video) as they are and returns its public URL.
  Future<UploadedMedia> upload({
    required MediaBucket bucket,
    required String folder,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    if (bytes.isEmpty) throw ArgumentError('Cannot upload empty data');
    final path = pathFor(folder, bytes, mimeType);
    await _backend.upload(
      bucket: bucket.id,
      path: path,
      bytes: bytes,
      contentType: mimeType,
      cacheSeconds: immutableCacheSeconds,
    );
    if (mimeType.startsWith('image/')) RecentUploads.add(path, bytes);
    return UploadedMedia(
      bucket: bucket,
      path: path,
      url: _backend.publicUrl(bucket.id, path),
    );
  }
}

final mediaRepositoryProvider = Provider<MediaRepository>(
  (ref) => MediaRepository(
    SupabaseStorageBackend(ref.watch(supabaseClientProvider)),
  ),
);
