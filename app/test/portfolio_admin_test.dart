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
import 'package:goldfish_aquarium/features/admin/cms/portfolio_admin_page.dart';
import 'package:goldfish_aquarium/features/cms/cms_models.dart';
import 'package:goldfish_aquarium/shared/admin_image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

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

Map<String, dynamic> proj(
  String id,
  String title,
  int order, {
  bool published = true,
  String? image,
  String style = 'dutch',
  String? tank,
}) => {
  'id': id,
  'title': title,
  'style': style,
  'description': null,
  'tank_size': tank,
  'image_path': image,
  'is_published': published,
  'sort_order': order,
};

class Db {
  List<Map<String, dynamic>> rows = [
    proj('a', 'Koi pond', 0, tank: '6 ft'),
    proj('b', 'Nano reef', 1, published: false, style: 'marine_reef'),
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

Future<void> pump(WidgetTester tester, Db db, {PickedFile? pick}) async {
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
          body: PortfolioAdminPage(
            picker: pick == null ? null : () async => pick,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('ProjectDraft', () {
    test('validation', () {
      expect(const ProjectDraft().validate(), isNotNull);
      expect(const ProjectDraft(title: 'T').validate(), isNull);
      expect(
        ProjectDraft(title: 'T', tankSize: 'x' * 41).validate(),
        isNotNull,
      );
      expect(
        ProjectDraft(title: 'T', description: 'x' * 2001).validate(),
        isNotNull,
      );
    });
    test('row trims, nulls blanks and carries style and visibility', () {
      final r = const ProjectDraft(
        title: ' T ',
        style: PortfolioStyle.iwagumi,
        description: '  ',
        tankSize: ' 4ft ',
        isPublished: false,
      ).toRow();
      expect(r, {
        'title': 'T',
        'style': 'iwagumi',
        'description': null,
        'tank_size': '4ft',
        'image_path': null,
        'is_published': false,
      });
    });
    test('AdminProject round trips to a draft', () {
      final p = AdminProject.fromJson(
        proj('a', 'Koi', 0, tank: '6 ft', image: 'cms/x.webp'),
      );
      expect(p.toDraft().imagePath, 'cms/x.webp');
      expect(p.toDraft().tankSize, '6 ft');
    });
  });

  testWidgets('lists projects with style, tank size and hidden marker', (
    tester,
  ) async {
    await pump(tester, Db());
    expect(find.text('Koi pond'), findsOneWidget);
    expect(find.text('Dutch · 6 ft'), findsOneWidget);
    expect(find.text('Marine Reef · Hidden'), findsOneWidget);
  });

  testWidgets('empty state', (tester) async {
    await pump(tester, Db()..rows = []);
    expect(find.textContaining('No projects yet'), findsOneWidget);
  });

  testWidgets(
    'add: title required, then saved at the end with the chosen style',
    (tester) async {
      final db = Db();
      await pump(tester, db);
      await tester.tap(find.byKey(const Key('add-project')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('project-save')));
      await tester.pumpAndSettle();
      expect(find.text('Enter a title'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('project-title')),
        'Iwagumi 90cm',
      );
      await tester.tap(find.byKey(const Key('project-style')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Iwagumi').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('project-save')));
      await tester.pumpAndSettle();
      expect(db.rows.last['title'], 'Iwagumi 90cm');
      expect(db.rows.last['style'], 'iwagumi');
      expect(db.rows.last['sort_order'], 2);
      expect(db.rows.last['is_published'], true);
      expect(find.text('Iwagumi 90cm'), findsOneWidget);
    },
  );

  testWidgets('upload a photo in the dialog and save it with the project', (
    tester,
  ) async {
    final file = PickedFile(
      name: 'p.jpg',
      sizeBytes: 8,
      mimeType: 'image/jpeg',
      readBytes: () async =>
          Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4]),
    );
    final db = Db();
    await pump(tester, db, pick: file);
    await tester.tap(find.byKey(const Key('add-project')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Upload photo'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('project-image')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('project-title')),
      'With photo',
    );
    await tester.tap(find.byKey(const Key('project-save')));
    await tester.pumpAndSettle();
    expect(db.rows.last['image_path'], startsWith('portfolio/'));
  });

  testWidgets('edit prefills; the visibility switch hides a project', (
    tester,
  ) async {
    final db = Db();
    await pump(tester, db);
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('project-a')),
        matching: find.byTooltip('Edit'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, 'Koi pond'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, '6 ft'), findsOneWidget);
    await tester.tap(find.byKey(const Key('project-published')));
    await tester.tap(find.byKey(const Key('project-save')));
    await tester.pumpAndSettle();
    expect(db.rows.firstWhere((r) => r['id'] == 'a')['is_published'], false);
    expect(find.text('Dutch · 6 ft · Hidden'), findsOneWidget);
  });

  testWidgets('dragging a row changes and saves the order', (tester) async {
    final db = Db()
      ..rows = [
        for (final (i, t) in ['A', 'B', 'C', 'D'].indexed) proj(t, 'P$t', i),
      ];
    await pump(tester, db);
    Finder row(String id) => find.byKey(Key('project-$id'));
    String shown() {
      final rows = ['A', 'B', 'C', 'D'];
      double y(String r) => tester.getTopLeft(find.text('P$r')).dy;
      return (rows..sort((a, b) => y(a).compareTo(y(b)))).join();
    }

    final step =
        tester.getTopLeft(row('B')).dy - tester.getTopLeft(row('A')).dy;
    expect(find.byTooltip('Move up'), findsNothing);
    await dragRow(tester, row('C'), -step);
    expect(shown(), 'ACBD');
    await dragRow(tester, row('D'), -3 * step);
    expect(shown(), 'DACB');
    expect(
      {for (final r in db.rows) r['id']: r['sort_order']},
      {'D': 0, 'A': 1, 'C': 2, 'B': 3},
    );
  });

  testWidgets('a move that cannot be saved goes back', (tester) async {
    final db = Db();
    await pump(tester, db);
    db.fail = true;
    await dragRow(tester, find.byKey(const Key('project-a')), 110);
    double y(String t) => tester.getTopLeft(find.text(t)).dy;
    expect(y('Koi pond'), lessThan(y('Nano reef')));
    expect(find.textContaining('Could not save'), findsOneWidget);
  });

  testWidgets('removing the photo clears the image path', (tester) async {
    final db = Db()..rows = [proj('a', 'Koi', 0, image: 'cms/x.webp')];
    await pump(tester, db);
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('project-a')),
        matching: find.byTooltip('Edit'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('remove-image')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('project-save')));
    await tester.pumpAndSettle();
    expect(db.rows.single['image_path'], isNull);
  });

  testWidgets('move down swaps order', (tester) async {
    final db = Db();
    await pump(tester, db);
    await dragRow(tester, find.byKey(const Key('project-a')), 110);
    double y(String t) => tester.getTopLeft(find.text(t)).dy;
    expect(y('Nano reef'), lessThan(y('Koi pond')));
  });

  testWidgets('delete asks first', (tester) async {
    final db = Db();
    await pump(tester, db);
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('project-a')),
        matching: find.byTooltip('Delete'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(db.rows.length, 2);
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('project-a')),
        matching: find.byTooltip('Delete'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-confirm')));
    await tester.pumpAndSettle();
    expect(db.rows.length, 1);
    expect(find.text('Koi pond'), findsNothing);
  });

  testWidgets('a failed save is reported and the list is unchanged', (
    tester,
  ) async {
    final db = Db()..fail = true;
    await pump(tester, db);
    await tester.tap(find.byKey(const Key('add-project')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('project-title')), 'X');
    await tester.tap(find.byKey(const Key('project-save')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not save'), findsOneWidget);
    expect(db.rows.length, 2);
  });

  testWidgets('a project removed meanwhile is reported, not faked as saved', (
    tester,
  ) async {
    final db = Db()..affected = 0;
    await pump(tester, db);
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('project-a')),
        matching: find.byTooltip('Delete'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-confirm')));
    await tester.pumpAndSettle();
    expect(find.textContaining('no longer exists'), findsOneWidget);
  });
}
