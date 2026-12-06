import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/core/media/file_picker.dart';
import 'package:goldfish_aquarium/core/media/image_processor.dart';
import 'package:goldfish_aquarium/core/media/media_repository.dart';
import 'package:goldfish_aquarium/core/media/media_url.dart';
import 'package:goldfish_aquarium/core/media/upload_pipeline.dart';
import 'package:goldfish_aquarium/features/admin/cms/admin_cms_models.dart';
import 'package:goldfish_aquarium/features/admin/cms/admin_cms_repository.dart';
import 'package:goldfish_aquarium/features/admin/cms/transformations_admin_page.dart';
import 'package:goldfish_aquarium/shared/admin_image_picker.dart';
import 'package:material_ui/material_ui.dart';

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

Map<String, dynamic> tr(
  String id,
  int order, {
  String? caption,
  bool published = true,
}) => {
  'id': id,
  'caption': caption,
  'before_path': 'transformations/b$id.webp',
  'after_path': 'transformations/a$id.webp',
  'is_published': published,
  'sort_order': order,
};

class Db {
  List<Map<String, dynamic>> rows = [
    tr('a', 0, caption: 'Green to clear'),
    tr('b', 1, published: false),
  ];
  bool fail = false;
  int affected = 1;
  int n = 0;

  AdminCmsRepository get repo => AdminCmsRepository(
    fetchRows: (_) async => [...rows]
      ..sort(
        (a, b) => (a['sort_order'] as int).compareTo(b['sort_order'] as int),
      ),
    insertRow: (_, row) async {
      if (fail) throw Exception('x');
      rows = [
        ...rows,
        {...row, 'id': 'n${n++}'},
      ];
    },
    updateRow: (_, id, row) async {
      if (fail) throw Exception('x');
      if (affected > 0) {
        rows = [
          for (final r in rows) r['id'] == id ? {...r, ...row} : r,
        ];
      }
      return affected;
    },
    deleteRow: (_, id) async {
      if (fail) throw Exception('x');
      if (affected > 0) {
        rows = [
          for (final r in rows)
            if (r['id'] != id) r,
        ];
      }
      return affected;
    },
  );
}

/// Each pick returns different bytes, so before and after get different paths.
ImagePickerFn distinctPicker() {
  var n = 0;
  return () async {
    final k = n++;
    return PickedFile(
      name: 'p$k.jpg',
      sizeBytes: 8,
      mimeType: 'image/jpeg',
      readBytes: () async =>
          Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, k, 2, 3, 4]),
    );
  };
}

Future<void> pump(WidgetTester tester, Db db, {bool pick = false}) async {
  await tester.binding.setSurfaceSize(const Size(1000, 1400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        adminCmsRepositoryProvider.overrideWithValue(db.repo),
        mediaUrlProvider.overrideWithValue((p) => 'https://cdn.test/$p'),
        imageUploadPipelineProvider.overrideWithValue(
          ImageUploadPipeline(
            repository: MediaRepository(FakeBackend()),
            compress: (b, {inputMimeType}) async => CompressedImage(
              bytes: Uint8List.fromList(b.take(8).toList()),
              mimeType: 'image/webp',
              width: 1,
              height: 1,
            ),
          ),
        ),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: TransformationsAdminPage(
            picker: pick ? distinctPicker() : null,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder upload(String label) => find.widgetWithText(OutlinedButton, label);

void main() {
  group('TransformationDraft', () {
    test('both photos are required', () {
      expect(
        const TransformationDraft().validate(),
        'Upload the before photo.',
      );
      expect(
        const TransformationDraft(beforePath: 'b').validate(),
        'Upload the after photo.',
      );
      expect(
        const TransformationDraft(beforePath: 'b', afterPath: 'a').validate(),
        isNull,
      );
      expect(
        TransformationDraft(
          beforePath: 'b',
          afterPath: 'a',
          caption: 'x' * 201,
        ).validate(),
        isNotNull,
      );
    });
    test('row trims the caption and nulls a blank one', () {
      expect(
        const TransformationDraft(
          caption: '  ',
          beforePath: 'b',
          afterPath: 'a',
        ).toRow()['caption'],
        isNull,
      );
      expect(
        const TransformationDraft(
          caption: ' Hi ',
          beforePath: 'b',
          afterPath: 'a',
        ).toRow()['caption'],
        'Hi',
      );
    });
  });

  testWidgets('lists pairs; a missing caption and hidden ones are marked', (
    tester,
  ) async {
    await pump(tester, Db());
    expect(find.text('Green to clear'), findsOneWidget);
    expect(find.text('No caption'), findsOneWidget);
    expect(find.text('Hidden'), findsOneWidget);
  });

  testWidgets('empty state', (tester) async {
    await pump(tester, Db()..rows = []);
    expect(find.textContaining('No before/after pairs yet'), findsOneWidget);
  });

  testWidgets('saving without photos explains what is missing', (tester) async {
    final db = Db();
    await pump(tester, db);
    await tester.tap(find.byKey(const Key('add-transformation')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pair-save')));
    await tester.pumpAndSettle();
    expect(find.text('Upload the before photo.'), findsOneWidget);
    expect(db.rows.length, 2);
  });

  testWidgets('only one photo is still refused', (tester) async {
    final db = Db();
    await pump(tester, db, pick: true);
    await tester.tap(find.byKey(const Key('add-transformation')));
    await tester.pumpAndSettle();
    await tester.tap(upload('Upload').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pair-save')));
    await tester.pumpAndSettle();
    expect(find.text('Upload the after photo.'), findsOneWidget);
    expect(db.rows.length, 2);
  });

  testWidgets('both photos + caption are saved at the end of the list', (
    tester,
  ) async {
    final db = Db();
    await pump(tester, db, pick: true);
    await tester.tap(find.byKey(const Key('add-transformation')));
    await tester.pumpAndSettle();
    await tester.tap(upload('Upload').first); // before
    await tester.pumpAndSettle();
    await tester.tap(upload('Upload').first); // after (before is now "Replace")
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('before-image')), findsOneWidget);
    expect(find.byKey(const Key('after-image')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('pair-caption')),
      '  After the rescape ',
    );
    await tester.tap(find.byKey(const Key('pair-save')));
    await tester.pumpAndSettle();
    final r = db.rows.last;
    expect(r['caption'], 'After the rescape');
    expect(r['before_path'], startsWith('transformations/'));
    expect(r['after_path'], startsWith('transformations/'));
    expect(r['before_path'], isNot(r['after_path']));
    expect(r['sort_order'], 2);
  });

  testWidgets('edit keeps the photos, can hide the pair', (tester) async {
    final db = Db();
    await pump(tester, db);
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('transformation-a')),
        matching: find.byTooltip('Edit'),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.widgetWithText(TextFormField, 'Green to clear'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('before-image')), findsOneWidget);
    await tester.tap(find.byKey(const Key('pair-published')));
    await tester.tap(find.byKey(const Key('pair-save')));
    await tester.pumpAndSettle();
    final r = db.rows.firstWhere((r) => r['id'] == 'a');
    expect(r['is_published'], false);
    expect(r['before_path'], 'transformations/ba.webp');
  });

  testWidgets('replace only the after photo', (tester) async {
    final db = Db();
    await pump(tester, db, pick: true);
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('transformation-a')),
        matching: find.byTooltip('Edit'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(upload('Replace').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pair-save')));
    await tester.pumpAndSettle();
    final r = db.rows.firstWhere((r) => r['id'] == 'a');
    expect(r['before_path'], 'transformations/ba.webp');
    expect(r['after_path'], isNot('transformations/aa.webp'));
  });

  testWidgets('move and delete', (tester) async {
    final db = Db();
    await pump(tester, db);
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('transformation-a')),
        matching: find.byTooltip('Move down'),
      ),
    );
    await tester.pumpAndSettle();
    expect(db.rows.firstWhere((r) => r['id'] == 'a')['sort_order'], 1);
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('transformation-a')),
        matching: find.byTooltip('Delete'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(db.rows.length, 2);
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('transformation-a')),
        matching: find.byTooltip('Delete'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-confirm')));
    await tester.pumpAndSettle();
    expect(db.rows.length, 1);
  });

  testWidgets('a failed delete is reported and the pair stays', (tester) async {
    final db = Db()..fail = true;
    await pump(tester, db);
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('transformation-a')),
        matching: find.byTooltip('Delete'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-confirm')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not save'), findsOneWidget);
    expect(find.text('Green to clear'), findsOneWidget);
  });
}
