import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/core/media/media_repository.dart';

class FakeBackend implements StorageBackend {
  final calls = <Map<String, Object?>>[];
  Object? failWith;

  @override
  Future<void> upload({
    required String bucket,
    required String path,
    required Uint8List bytes,
    required String contentType,
    required int cacheSeconds,
  }) async {
    if (failWith != null) throw failWith!;
    calls.add({
      'bucket': bucket,
      'path': path,
      'length': bytes.length,
      'contentType': contentType,
      'cacheSeconds': cacheSeconds,
    });
  }

  @override
  String publicUrl(String bucket, String path) =>
      'https://example.supabase.co/storage/v1/object/public/$bucket/$path';
}

void main() {
  final bytes = Uint8List.fromList(List.generate(100, (i) => i));

  group('pathFor', () {
    test('is content-addressed: same bytes -> same path', () {
      final a = MediaRepository.pathFor('items', bytes, 'image/webp');
      final b = MediaRepository.pathFor(
        'items',
        Uint8List.fromList(bytes),
        'image/webp',
      );
      expect(a, b);
      expect(a, matches(RegExp(r'^items/[0-9a-f]{16}\.webp$')));
    });

    test('different bytes -> different path', () {
      final other = Uint8List.fromList([...bytes, 1]);
      expect(
        MediaRepository.pathFor('items', bytes, 'image/webp'),
        isNot(MediaRepository.pathFor('items', other, 'image/webp')),
      );
    });

    test('extension follows the MIME type', () {
      expect(
        MediaRepository.pathFor('x', bytes, 'image/jpeg'),
        endsWith('.jpg'),
      );
    });

    test('allows nested folders, rejects unsafe ones', () {
      expect(
        MediaRepository.pathFor('items/oranda-1', bytes, 'image/webp'),
        startsWith('items/oranda-1/'),
      );
      for (final bad in [
        '',
        '../etc',
        '/abs',
        'a//b',
        'Has Space',
        'a/..',
        'UPPER',
      ]) {
        expect(
          () => MediaRepository.pathFor(bad, bytes, 'image/webp'),
          throwsArgumentError,
          reason: bad,
        );
      }
    });
  });

  group('upload', () {
    test(
      'sends bytes with a one-year cache header and returns the public URL',
      () async {
        final backend = FakeBackend();
        final repo = MediaRepository(backend);

        final result = await repo.upload(
          bucket: MediaBucket.publicMedia,
          folder: 'items',
          bytes: bytes,
          mimeType: 'image/webp',
        );

        expect(backend.calls, hasLength(1));
        final call = backend.calls.single;
        expect(call['bucket'], 'public-media');
        expect(call['contentType'], 'image/webp');
        expect(call['cacheSeconds'], 31536000);
        expect(call['length'], 100);
        expect(call['path'], result.path);
        expect(result.url, endsWith('/public/public-media/${result.path}'));
        expect(result.bucket, MediaBucket.publicMedia);
      },
    );

    test('cms bucket id matches the migration', () {
      expect(MediaBucket.cmsMedia.id, 'cms-media');
      expect(MediaBucket.publicMedia.id, 'public-media');
    });

    test('rejects empty data without calling storage', () async {
      final backend = FakeBackend();
      expect(
        () => MediaRepository(backend).upload(
          bucket: MediaBucket.cmsMedia,
          folder: 'x',
          bytes: Uint8List(0),
          mimeType: 'image/webp',
        ),
        throwsArgumentError,
      );
      expect(backend.calls, isEmpty);
    });

    test('storage errors propagate to the caller', () async {
      final backend = FakeBackend()..failWith = StateError('permission denied');
      expect(
        () => MediaRepository(backend).upload(
          bucket: MediaBucket.publicMedia,
          folder: 'items',
          bytes: bytes,
          mimeType: 'image/webp',
        ),
        throwsStateError,
      );
    });
  });
}
