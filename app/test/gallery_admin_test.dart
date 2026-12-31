import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/core/media/file_picker.dart';
import 'package:goldfish_aquarium/core/media/image_processor.dart';
import 'package:goldfish_aquarium/core/media/media_repository.dart';
import 'package:goldfish_aquarium/core/media/media_url.dart';
import 'package:goldfish_aquarium/core/media/upload_pipeline.dart';
import 'package:goldfish_aquarium/features/admin/cms/admin_cms_repository.dart';
import 'package:goldfish_aquarium/features/admin/cms/gallery_admin_page.dart';
import 'package:goldfish_aquarium/shared/admin_image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

class _Backend implements StorageBackend {
  @override
  Future<void> upload({
    required String bucket,
    required String path,
    required Uint8List bytes,
    required String contentType,
    required int cacheSeconds,
  }) async {}
  @override
  String publicUrl(String bucket, String path) => 'https://cdn.test/$path';
}

Map<String, dynamic> row(String id, int order, {String? video}) => {
  'id': id,
  'category': 'fish',
  'caption': 'Photo $id',
  'image_path': 'brand/gallery/$id.webp',
  'thumb_path': 'brand/gallery/$id-s.webp',
  'video_path': video,
  'ratio': 1.5,
  'sort_order': order,
};

void main() {
  late List<Map<String, dynamic>> rows;
  setUp(
    () => rows = [
      row('a', 0),
      row('b', 1, video: 'brand/gallery/b.mp4'),
      row('c', 2),
    ],
  );

  Future<void> pump(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mediaUrlProvider.overrideWithValue((p) => 'https://cdn.test/$p'),
          adminCmsRepositoryProvider.overrideWithValue(
            AdminCmsRepository(
              fetchRows: (_) async => [...rows]
                ..sort(
                  (a, b) => (a['sort_order'] as int).compareTo(
                    b['sort_order'] as int,
                  ),
                ),
              insertRow: (table, r) async {
                expect(table, 'gallery_items');
                rows.add({...r, 'id': 'new'});
              },
              updateRow: (_, id, r) async {
                rows.firstWhere((x) => x['id'] == id).addAll(r);
                return 1;
              },
              deleteRow: (_, id) async {
                rows.removeWhere((x) => x['id'] == id);
                return 1;
              },
            ),
          ),
          imageUploadPipelineProvider.overrideWithValue(
            ImageUploadPipeline(
              repository: MediaRepository(_Backend()),
              compress: (b, {inputMimeType}) async => CompressedImage(
                bytes: Uint8List.fromList([9, 9, 9]),
                mimeType: 'image/webp',
                width: 3,
                height: 4,
              ),
            ),
          ),
          galleryThumbnailProvider.overrideWithValue(
            (_) async => (path: 'gallery/small.webp', ratio: 0.75),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: GalleryAdminPage(
              picker: () async => PickedFile(
                name: 'p.jpg',
                sizeBytes: jpeg.length,
                mimeType: 'image/jpeg',
                readBytes: () async => jpeg,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder inRow(String id, String tip) => find.descendant(
    of: find.byKey(Key('gallery-$id')),
    matching: find.byTooltip(tip),
  );

  testWidgets('add: needs a photo, then goes first', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key('add-gallery')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('gallery-save')));
    await tester.pumpAndSettle();
    expect(find.textContaining('first'), findsOneWidget);
    expect(rows, hasLength(3));

    await tester.tap(find.text('Upload photo'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('gallery-image')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('gallery-caption')),
      ' New tank ',
    );
    await tester.tap(find.byKey(const Key('gallery-save')));
    await tester.pumpAndSettle();
    final added = rows.last;
    expect(added['image_path'], startsWith('gallery/'));
    expect(added['thumb_path'], 'gallery/small.webp');
    expect(added['ratio'], 0.75);
    expect(added['caption'], 'New tank');
    expect(added['category'], 'tanks');
    expect(added['video_path'], isNull);
    expect(added['sort_order'], -1);
    expect(
      tester.getTopLeft(find.text('New tank')).dy,
      lessThan(tester.getTopLeft(find.text('Photo a')).dy),
    );
  });

  testWidgets('delete asks first', (tester) async {
    await pump(tester);
    await tester.tap(inRow('a', 'Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(rows, hasLength(3));
    await tester.tap(inRow('a', 'Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-confirm')));
    await tester.pumpAndSettle();
    expect(rows.map((r) => r['id']), ['b', 'c']);
    expect(find.text('Photo a'), findsNothing);
  });

  testWidgets('editing a caption keeps the video', (tester) async {
    await pump(tester);
    await tester.tap(inRow('b', 'Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('gallery-caption')), 'Shoal');
    await tester.tap(find.byKey(const Key('gallery-save')));
    await tester.pumpAndSettle();
    final b = rows.firstWhere((r) => r['id'] == 'b');
    expect(b['caption'], 'Shoal');
    expect(b['video_path'], 'brand/gallery/b.mp4');
    expect(b['category'], 'fish');
  });

  testWidgets('drag changes the order', (tester) async {
    await pump(tester);
    final step =
        tester.getTopLeft(find.text('Photo b')).dy -
        tester.getTopLeft(find.text('Photo a')).dy;
    await dragRow(tester, find.byKey(const Key('gallery-c')), -2 * step);
    rows.sort(
      (a, b) => (a['sort_order'] as int).compareTo(b['sort_order'] as int),
    );
    expect(rows.map((r) => r['id']), ['c', 'a', 'b']);
  });
}
