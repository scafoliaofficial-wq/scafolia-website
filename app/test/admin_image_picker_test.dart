import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/core/media/file_picker.dart';
import 'package:goldfish_aquarium/core/media/image_processor.dart';
import 'package:goldfish_aquarium/core/media/media_repository.dart';
import 'package:goldfish_aquarium/core/media/upload_pipeline.dart';
import 'package:goldfish_aquarium/shared/admin_image_picker.dart';
import 'package:material_ui/material_ui.dart';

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
      'bytes': bytes,
      'type': contentType,
    });
  }

  @override
  String publicUrl(String bucket, String path) =>
      'https://cdn.test/$bucket/$path';
}

final _jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4]);
final _webpOut = Uint8List.fromList([9, 9, 9, 9]);

PickedFile pickedFile({
  String name = 'tank.jpg',
  String mime = 'image/jpeg',
  Uint8List? bytes,
  int? size,
}) {
  final data = bytes ?? _jpeg;
  return PickedFile(
    name: name,
    sizeBytes: size ?? data.length,
    mimeType: mime,
    readBytes: () async => data,
  );
}

Future<CompressedImage> fakeCompress(
  Uint8List b, {
  String? inputMimeType,
}) async => CompressedImage(
  bytes: _webpOut,
  mimeType: 'image/webp',
  width: 10,
  height: 10,
);

void main() {
  group('ImageUploadPipeline', () {
    test(
      'validates, compresses, uploads the compressed bytes, reports stages',
      () async {
        final backend = FakeBackend();
        final pipeline = ImageUploadPipeline(
          repository: MediaRepository(backend),
          compress: fakeCompress,
        );
        final stages = <UploadStage>[];

        final result = await pipeline.run(
          pickedFile(),
          bucket: MediaBucket.publicMedia,
          folder: 'items',
          onStage: stages.add,
        );

        expect(stages, UploadStage.values);
        expect(backend.calls.single['bytes'], _webpOut); // not the original
        expect(backend.calls.single['type'], 'image/webp');
        expect(result.url, startsWith('https://cdn.test/public-media/items/'));
        expect(result.path, endsWith('.webp'));
      },
    );

    test(
      'rejects a renamed non-image before compressing or uploading',
      () async {
        final backend = FakeBackend();
        var compressed = false;
        final pipeline = ImageUploadPipeline(
          repository: MediaRepository(backend),
          compress: (b, {inputMimeType}) async {
            compressed = true;
            return fakeCompress(b);
          },
        );
        final fake = pickedFile(
          bytes: Uint8List.fromList('MZ......'.codeUnits),
        );

        await expectLater(
          pipeline.run(fake, bucket: MediaBucket.publicMedia, folder: 'items'),
          throwsA(isA<Exception>()),
        );
        expect(compressed, isFalse);
        expect(backend.calls, isEmpty);
      },
    );

    test('rejects oversized files without reading them', () async {
      var read = false;
      final big = PickedFile(
        name: 'a.jpg',
        sizeBytes: 26 * 1024 * 1024,
        mimeType: 'image/jpeg',
        readBytes: () async {
          read = true;
          return _jpeg;
        },
      );
      final pipeline = ImageUploadPipeline(
        repository: MediaRepository(FakeBackend()),
        compress: fakeCompress,
      );
      await expectLater(
        pipeline.run(big, bucket: MediaBucket.publicMedia, folder: 'items'),
        throwsA(isA<Exception>()),
      );
      expect(read, isFalse);
    });
  });

  group('AdminImagePicker widget', () {
    late FakeBackend backend;

    Future<List<UploadedMedia>> pump(
      WidgetTester tester, {
      required ImagePickerFn picker,
    }) async {
      final uploaded = <UploadedMedia>[];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            imageUploadPipelineProvider.overrideWithValue(
              ImageUploadPipeline(
                repository: MediaRepository(backend),
                compress: fakeCompress,
              ),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: AdminImagePicker(
                bucket: MediaBucket.publicMedia,
                folder: 'items',
                picker: picker,
                onUploaded: uploaded.add,
              ),
            ),
          ),
        ),
      );
      return uploaded;
    }

    setUp(() => backend = FakeBackend());

    testWidgets('uploads and reports the public URL', (tester) async {
      final uploaded = await pump(tester, picker: () async => pickedFile());
      await tester.tap(find.text('Upload image'));
      await tester.pumpAndSettle();

      expect(uploaded, hasLength(1));
      expect(uploaded.single.url, startsWith('https://cdn.test/'));
      expect(find.text('Upload image'), findsOneWidget); // back to idle
    });

    testWidgets('shows the photo until the page has taken it over', (
      tester,
    ) async {
      final saved = Completer<void>();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            imageUploadPipelineProvider.overrideWithValue(
              ImageUploadPipeline(
                repository: MediaRepository(backend),
                compress: fakeCompress,
              ),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: AdminImagePicker(
                bucket: MediaBucket.publicMedia,
                folder: 'items',
                uploadedNote: 'Press Save',
                picker: () async => pickedFile(),
                onUploaded: (_) => saved.future,
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Upload image'));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const Key('upload-preview')), findsOneWidget);
      expect(find.text('Press Save'), findsNothing);
      saved.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('upload-preview')), findsNothing);
      expect(find.text('Press Save'), findsOneWidget);
    });

    testWidgets('cancelling the dialog does nothing', (tester) async {
      final uploaded = await pump(tester, picker: () async => null);
      await tester.tap(find.text('Upload image'));
      await tester.pumpAndSettle();

      expect(uploaded, isEmpty);
      expect(backend.calls, isEmpty);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('shows a friendly validation message', (tester) async {
      final uploaded = await pump(
        tester,
        picker: () async =>
            pickedFile(name: 'doc.pdf', mime: 'application/pdf'),
      );
      await tester.tap(find.text('Upload image'));
      await tester.pumpAndSettle();

      expect(uploaded, isEmpty);
      expect(find.textContaining('JPEG, PNG or WebP'), findsOneWidget);
    });

    testWidgets('shows a generic message when the upload fails', (
      tester,
    ) async {
      backend.failWith = StateError('403 row-level security');
      final uploaded = await pump(tester, picker: () async => pickedFile());
      await tester.tap(find.text('Upload image'));
      await tester.pumpAndSettle();

      expect(uploaded, isEmpty);
      expect(find.textContaining('Upload failed'), findsOneWidget);
      expect(
        find.textContaining('row-level'),
        findsNothing,
      ); // no raw error leaked
    });

    testWidgets('a slow file dialog still completes and uploads', (
      tester,
    ) async {
      final gate = Completer<PickedFile?>();
      final uploaded = await pump(tester, picker: () => gate.future);
      await tester.tap(find.text('Upload image'));
      await tester.pump();
      // dialog still open: picker has not returned yet
      gate.complete(
        PickedFile(
          name: 'a.jpg',
          sizeBytes: _jpeg.length,
          mimeType: 'image/jpeg',
          readBytes: () async => _jpeg,
        ),
      );
      await tester.pumpAndSettle();
      expect(uploaded, hasLength(1));
    });
  });
}
