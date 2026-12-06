import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/core/media/file_picker.dart';
import 'package:goldfish_aquarium/core/media/image_processor.dart';
import 'package:goldfish_aquarium/core/media/media_repository.dart';
import 'package:goldfish_aquarium/core/media/media_url.dart';
import 'package:goldfish_aquarium/core/media/upload_pipeline.dart';
import 'package:goldfish_aquarium/features/admin/inventory/admin_inventory_repository.dart';
import 'package:goldfish_aquarium/features/admin/inventory/images_editor.dart';
import 'package:goldfish_aquarium/features/admin/inventory/item_image_model.dart';
import 'package:goldfish_aquarium/shared/admin_image_picker.dart';
import 'package:material_ui/material_ui.dart';

AdminImage img(String id, int sort, {bool primary = false}) => AdminImage(
  id: id,
  itemId: 'i1',
  path: 'items/$id.webp',
  sortOrder: sort,
  isPrimary: primary,
);

List<String> ids(List<AdminImage> l) => [for (final i in l) i.id];

class FakeBackend implements StorageBackend {
  @override
  Future<void> upload({
    required String bucket,
    required String path,
    required Uint8List bytes,
    required String contentType,
    required int cacheSeconds,
  }) async {}

  @override
  String publicUrl(String bucket, String path) =>
      'https://cdn.test/$bucket/$path';
}

class Db {
  Db(this.rows);
  List<Map<String, dynamic>> rows;
  final inserted = <Map<String, dynamic>>[];
  final deleted = <String>[];
  final upserts = <List<Map<String, dynamic>>>[];
  Object? failUpsert;
}

Future<Db> pump(
  WidgetTester tester,
  List<AdminImage> start, {
  Object? failUpsert,
  PickedFile? pick,
}) async {
  final db = Db([for (final i in start) i.toRow()])..failUpsert = failUpsert;
  await tester.binding.setSurfaceSize(const Size(1000, 1400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final repo = AdminInventoryRepository(
    () async => [],
    fetchImages: (_) async => db.rows,
    insertImage: (row) async {
      db.inserted.add(row);
      db.rows = [
        ...db.rows,
        {...row, 'id': 'new${db.inserted.length}'},
      ];
    },
    deleteImageRow: (id) async {
      db.deleted.add(id);
      db.rows = [
        for (final r in db.rows)
          if (r['id'] != id) r,
      ];
    },
    upsertImages: (rows) async {
      if (db.failUpsert != null) throw db.failUpsert!;
      db.upserts.add(rows);
      db.rows = rows;
    },
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        adminInventoryRepositoryProvider.overrideWithValue(repo),
        mediaUrlProvider.overrideWithValue((p) => 'https://cdn.test/$p'),
        imageUploadPipelineProvider.overrideWithValue(
          ImageUploadPipeline(
            repository: MediaRepository(FakeBackend()),
            compress: (b, {inputMimeType}) async => CompressedImage(
              bytes: Uint8List.fromList([9, 9, 9]),
              mimeType: 'image/webp',
              width: 1,
              height: 1,
            ),
          ),
        ),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ImagesEditor(
              itemId: 'i1',
              picker: pick == null ? null : () async => pick,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}

void main() {
  group('ImageOrder', () {
    test('normalize numbers by position and keeps exactly one primary', () {
      final n = ImageOrder.normalize([
        img('a', 5),
        img('b', 9, primary: true),
        img('c', 1, primary: true),
      ]);
      expect(n.map((i) => i.sortOrder), [0, 1, 2]);
      expect(n.where((i) => i.isPrimary).map((i) => i.id), [
        'b',
      ]); // first marked wins
    });

    test('no primary marked -> first becomes primary; empty stays empty', () {
      final n = ImageOrder.normalize([img('a', 0), img('b', 1)]);
      expect(n.first.isPrimary, isTrue);
      expect(n.last.isPrimary, isFalse);
      expect(ImageOrder.normalize(const []), isEmpty);
    });

    test('setPrimary moves the star without reordering', () {
      final r = ImageOrder.setPrimary([
        img('a', 0, primary: true),
        img('b', 1),
      ], 'b');
      expect(ids(r), ['a', 'b']);
      expect(r.map((i) => i.isPrimary), [false, true]);
    });

    test('move swaps and renumbers; out of range changes nothing', () {
      final list = [img('a', 0, primary: true), img('b', 1), img('c', 2)];
      expect(ids(ImageOrder.move(list, 0, 1)), ['b', 'a', 'c']);
      expect(ImageOrder.move(list, 0, 1).map((i) => i.sortOrder), [0, 1, 2]);
      expect(ids(ImageOrder.move(list, 0, -1)), ['a', 'b', 'c']);
      expect(ids(ImageOrder.move(list, 2, 1)), ['a', 'b', 'c']);
      // The primary photo stays primary when it moves.
      expect(
        ImageOrder.move(list, 0, 1).firstWhere((i) => i.id == 'a').isPrimary,
        isTrue,
      );
    });

    test('removing the primary promotes the first remaining photo', () {
      final r = ImageOrder.remove([
        img('a', 0, primary: true),
        img('b', 1),
        img('c', 2),
      ], 'a');
      expect(ids(r), ['b', 'c']);
      expect(r.first.isPrimary, isTrue);
      expect(r.map((i) => i.sortOrder), [0, 1]);
      expect(ImageOrder.remove([img('a', 0, primary: true)], 'a'), isEmpty);
    });
  });

  testWidgets(
    'shows photos, marks the main one, and an empty message when none',
    (tester) async {
      await pump(tester, [img('a', 0, primary: true), img('b', 1)]);
      expect(find.byKey(const Key('photo-a')), findsOneWidget);
      expect(find.byKey(const Key('photo-b')), findsOneWidget);
      expect(find.byTooltip('Main photo'), findsOneWidget);
      expect(find.byTooltip('Make main photo'), findsOneWidget);
      await pump(tester, []);
      expect(find.text('No photos yet.'), findsOneWidget);
    },
  );

  testWidgets('Make main photo saves the new primary', (tester) async {
    final db = await pump(tester, [img('a', 0, primary: true), img('b', 1)]);
    await tester.tap(find.byTooltip('Make main photo'));
    await tester.pumpAndSettle();
    final saved = db.upserts.single;
    expect(saved.firstWhere((r) => r['id'] == 'b')['is_primary'], isTrue);
    expect(saved.firstWhere((r) => r['id'] == 'a')['is_primary'], isFalse);
  });

  testWidgets('Move later reorders and saves positions', (tester) async {
    final db = await pump(tester, [
      img('a', 0, primary: true),
      img('b', 1),
      img('c', 2),
    ]);
    await tester.tap(find.byTooltip('Move later').first);
    await tester.pumpAndSettle();
    expect(db.upserts.single.map((r) => (r['id'], r['sort_order'])), [
      ('b', 0),
      ('a', 1),
      ('c', 2),
    ]);
  });

  testWidgets('first photo cannot move earlier, last cannot move later', (
    tester,
  ) async {
    await pump(tester, [img('a', 0, primary: true), img('b', 1)]);
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.arrow_back).first,
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.arrow_forward).last,
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets(
    'delete asks first; confirming deletes and renumbers, cancelling does nothing',
    (tester) async {
      final db = await pump(tester, [img('a', 0, primary: true), img('b', 1)]);
      await tester.tap(find.byTooltip('Delete photo').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(db.deleted, isEmpty);

      await tester.tap(find.byTooltip('Delete photo').first);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(db.deleted, ['a']);
      // The remaining photo is now first and primary.
      final left = db.upserts.single.single;
      expect(left['id'], 'b');
      expect(left['sort_order'], 0);
      expect(left['is_primary'], isTrue);
    },
  );

  testWidgets('deleting the last photo sends no renumbering', (tester) async {
    final db = await pump(tester, [img('a', 0, primary: true)]);
    await tester.tap(find.byTooltip('Delete photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(db.deleted, ['a']);
    expect(db.upserts, isEmpty);
    expect(find.text('No photos yet.'), findsOneWidget);
  });

  testWidgets(
    'uploading adds a photo at the end; the first one becomes primary',
    (tester) async {
      final file = PickedFile(
        name: 'tank.jpg',
        sizeBytes: 8,
        mimeType: 'image/jpeg',
        readBytes: () async =>
            Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4]),
      );
      final db = await pump(tester, [], pick: file);
      await tester.tap(find.text('Upload photo'));
      await tester.pumpAndSettle();
      expect(db.inserted.single['item_id'], 'i1');
      expect(db.inserted.single['sort_order'], 0);
      expect(db.inserted.single['is_primary'], isTrue);
      expect(
        (db.inserted.single['path'] as String).startsWith('items/'),
        isTrue,
      );

      await tester.tap(find.text('Upload photo'));
      await tester.pumpAndSettle();
      expect(db.inserted.last['sort_order'], 1);
      expect(db.inserted.last['is_primary'], isFalse);
    },
  );

  testWidgets('a failed save shows an error', (tester) async {
    await pump(tester, [
      img('a', 0, primary: true),
      img('b', 1),
    ], failUpsert: Exception('offline'));
    await tester.tap(find.byTooltip('Make main photo'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Could not save the photo order'),
      findsOneWidget,
    );
  });
}
