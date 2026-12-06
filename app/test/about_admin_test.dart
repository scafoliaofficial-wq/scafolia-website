import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/core/media/file_picker.dart';
import 'package:goldfish_aquarium/core/media/image_processor.dart';
import 'package:goldfish_aquarium/core/media/media_repository.dart';
import 'package:goldfish_aquarium/core/media/media_url.dart';
import 'package:goldfish_aquarium/core/media/upload_pipeline.dart';
import 'package:goldfish_aquarium/features/admin/cms/about_admin_page.dart';
import 'package:goldfish_aquarium/features/admin/cms/admin_cms_models.dart';
import 'package:goldfish_aquarium/features/admin/cms/admin_cms_repository.dart';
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

Map<String, dynamic> ms(
  String id,
  String label,
  int value,
  int order, {
  String suffix = '+',
}) => {
  'id': id,
  'label': label,
  'value': value,
  'suffix': suffix,
  'sort_order': order,
};
Map<String, dynamic> pr(
  String id,
  String title,
  int order, {
  String? source,
  String? url,
  String? date,
}) => {
  'id': id,
  'title': title,
  'source': source,
  'url': url,
  'published_on': date,
  'sort_order': order,
};

class Db {
  Map<String, dynamic>? founder = {
    'name': 'Ravi',
    'headline': 'Aquascaper',
    'bio': 'Bio',
    'credentials': 'C',
    'photo_path': null,
  };
  List<Map<String, dynamic>> milestones = [
    ms('m1', 'Tanks built', 500, 0),
    ms('m2', 'Years', 12, 1),
  ];
  List<Map<String, dynamic>> press = [
    pr('p1', 'In The Hindu', 0, source: 'The Hindu', date: '2025-01-05'),
  ];
  final writes = <String>[];
  bool fail = false;
  int affected = 1;
  int ids = 0;

  List<Map<String, dynamic>> table(String t) =>
      t == 'milestones' ? milestones : press;
  void set(String t, List<Map<String, dynamic>> v) =>
      t == 'milestones' ? milestones = v : press = v;

  AdminCmsRepository get repo => AdminCmsRepository(
    fetchRows: (t) async {
      final rows = [...table(t)]
        ..sort(
          (a, b) => (a['sort_order'] as int).compareTo(b['sort_order'] as int),
        );
      return rows;
    },
    insertRow: (t, row) async {
      if (fail) throw Exception('x');
      writes.add('insert $t ${row['label'] ?? row['title']}');
      set(t, [
        ...table(t),
        {...row, 'id': 'n${ids++}'},
      ]);
    },
    updateRow: (t, id, row) async {
      if (fail) throw Exception('x');
      writes.add('update $t $id $row');
      if (affected > 0) {
        set(t, [
          for (final r in table(t)) r['id'] == id ? {...r, ...row} : r,
        ]);
      }
      return affected;
    },
    deleteRow: (t, id) async {
      if (fail) throw Exception('x');
      writes.add('delete $t $id');
      if (affected > 0) {
        set(t, [
          for (final r in table(t))
            if (r['id'] != id) r,
        ]);
      }
      return affected;
    },
    fetchFounder: () async => founder,
    upsertFounder: (row) async {
      if (fail) throw Exception('x');
      writes.add('founder ${row['name']}');
      founder = row;
    },
  );
}

Future<void> pump(WidgetTester tester, Db db, {PickedFile? pick}) async {
  await tester.binding.setSurfaceSize(const Size(1000, 3000));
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
          body: AboutAdminPage(picker: pick == null ? null : () async => pick),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

List<String> labels(Db db) => [
  for (final m
      in db.milestones..sort(
        (a, b) => (a['sort_order'] as int).compareTo(b['sort_order'] as int),
      ))
    m['label'] as String,
];

void main() {
  group('validators', () {
    test('founder name', () {
      expect(validateFounderName(' '), isNotNull);
      expect(validateFounderName('Ravi'), isNull);
      expect(validateFounderName('x' * 101), isNotNull);
    });
    test('milestone fields', () {
      expect(validateMilestoneLabel(''), isNotNull);
      expect(validateMilestoneValue('-1'), isNotNull);
      expect(validateMilestoneValue('1.5'), isNotNull);
      expect(validateMilestoneValue('0'), isNull);
      expect(validateMilestoneSuffix('123456789'), isNotNull);
    });
    test('press url only allows http(s)', () {
      expect(validatePressUrl(''), isNull);
      expect(validatePressUrl('https://example.com/a'), isNull);
      expect(validatePressUrl('javascript:alert(1)'), isNotNull);
      expect(validatePressUrl('example.com'), isNotNull);
      expect(validatePressUrl('ftp://x.com'), isNotNull);
    });
    test('press date must be a real calendar date', () {
      expect(validatePressDate(''), isNull);
      expect(validatePressDate('2025-01-05'), isNull);
      expect(validatePressDate('2025-02-31'), isNotNull);
      expect(validatePressDate('05/01/2025'), isNotNull);
    });
  });

  group('repository', () {
    test(
      'move renumbers every row by position, repairing equal positions',
      () async {
        final db = Db()
          ..milestones = [
            ms('a', 'A', 1, 0),
            ms('b', 'B', 1, 0),
            ms('c', 'C', 1, 0),
          ];
        final all = await db.repo.milestones();
        await db.repo.moveMilestone(all, 2, -1);
        expect(
          db.milestones.firstWhere((m) => m['id'] == 'c')['sort_order'],
          1,
        );
        expect(
          db.milestones.firstWhere((m) => m['id'] == 'b')['sort_order'],
          2,
        );
      },
    );
    test('moving past the ends changes nothing', () async {
      final db = Db();
      final all = await db.repo.milestones();
      await db.repo.moveMilestone(all, 0, -1);
      await db.repo.moveMilestone(all, 1, 1);
      expect(db.writes, isEmpty);
    });
    test('zero changed rows is an error', () async {
      final db = Db()..affected = 0;
      expect(
        () => db.repo.deleteMilestone('m1'),
        throwsA(isA<CmsAdminException>()),
      );
    });
    test('invalid input never reaches the server', () async {
      final db = Db();
      expect(
        () => db.repo.addPress('T', '', 'javascript:x', '', sortOrder: 0),
        throwsA(isA<CmsAdminException>()),
      );
      expect(
        () => db.repo.saveFounder(const FounderDraft()),
        throwsA(isA<CmsAdminException>()),
      );
      expect(db.writes, isEmpty);
    });
  });

  testWidgets('loads the founder and lists milestones and press', (
    tester,
  ) async {
    await pump(tester, Db());
    expect(find.widgetWithText(TextFormField, 'Ravi'), findsOneWidget);
    expect(find.text('500+ Tanks built'), findsOneWidget);
    expect(find.text('12+ Years'), findsOneWidget);
    expect(find.text('In The Hindu'), findsOneWidget);
    expect(find.text('The Hindu · 2025-01-05'), findsOneWidget);
  });

  testWidgets(
    'saving the founder trims and writes; blank optional fields become null',
    (tester) async {
      final db = Db();
      await pump(tester, db);
      await tester.enterText(
        find.byKey(const Key('founder-name')),
        '  Ravi K ',
      );
      await tester.enterText(find.byKey(const Key('founder-headline')), '   ');
      await tester.ensureVisible(find.byKey(const Key('founder-save')));
      await tester.tap(find.byKey(const Key('founder-save')));
      await tester.pumpAndSettle();
      expect(db.founder!['name'], 'Ravi K');
      expect(db.founder!['headline'], isNull);
      expect(db.founder!['id'], 1);
      expect(find.text('Founder profile saved.'), findsOneWidget);
    },
  );

  testWidgets('an empty founder name is refused', (tester) async {
    final db = Db();
    await pump(tester, db);
    await tester.enterText(find.byKey(const Key('founder-name')), '');
    await tester.ensureVisible(find.byKey(const Key('founder-save')));
    await tester.tap(find.byKey(const Key('founder-save')));
    await tester.pumpAndSettle();
    expect(find.text('Enter the founder name'), findsOneWidget);
    expect(db.writes, isEmpty);
  });

  testWidgets('uploading a photo sets it and it is saved with the profile', (
    tester,
  ) async {
    final file = PickedFile(
      name: 'me.jpg',
      sizeBytes: 8,
      mimeType: 'image/jpeg',
      readBytes: () async =>
          Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4]),
    );
    final db = Db();
    await pump(tester, db, pick: file);
    await tester.tap(find.text('Upload photo'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('founder-photo')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('founder-save')));
    await tester.tap(find.byKey(const Key('founder-save')));
    await tester.pumpAndSettle();
    expect(db.founder!['photo_path'], startsWith('cms/'));
  });

  testWidgets('add a milestone goes to the end with the next sort position', (
    tester,
  ) async {
    final db = Db();
    await pump(tester, db);
    await tester.tap(find.byKey(const Key('add-milestone')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('milestone-save')));
    await tester.pumpAndSettle();
    expect(find.text('Enter a label'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('milestone-label')),
      'Happy clients',
    );
    await tester.enterText(find.byKey(const Key('milestone-value')), '300');
    await tester.tap(find.byKey(const Key('milestone-save')));
    await tester.pumpAndSettle();
    expect(db.milestones.last['label'], 'Happy clients');
    expect(db.milestones.last['sort_order'], 2);
    expect(find.text('300+ Happy clients'), findsOneWidget);
  });

  testWidgets('edit a milestone', (tester) async {
    final db = Db();
    await pump(tester, db);
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('milestone-m1')),
        matching: find.byTooltip('Edit'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('milestone-value')), '650');
    await tester.tap(find.byKey(const Key('milestone-save')));
    await tester.pumpAndSettle();
    expect(find.text('650+ Tanks built'), findsOneWidget);
  });

  testWidgets('move a milestone down swaps the order', (tester) async {
    final db = Db();
    await pump(tester, db);
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('milestone-m1')),
        matching: find.byTooltip('Move down'),
      ),
    );
    await tester.pumpAndSettle();
    expect(labels(db), ['Years', 'Tanks built']);
    double y(String t) => tester.getTopLeft(find.text(t)).dy;
    expect(y('12+ Years'), lessThan(y('500+ Tanks built')));
  });

  testWidgets('first milestone cannot move up, last cannot move down', (
    tester,
  ) async {
    await pump(tester, Db());
    expect(
      tester
          .widget<IconButton>(
            find.descendant(
              of: find.byKey(const Key('milestone-m1')),
              matching: find.widgetWithIcon(IconButton, Icons.arrow_upward),
            ),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<IconButton>(
            find.descendant(
              of: find.byKey(const Key('milestone-m2')),
              matching: find.widgetWithIcon(IconButton, Icons.arrow_downward),
            ),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets('delete asks first', (tester) async {
    final db = Db();
    await pump(tester, db);
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('milestone-m1')),
        matching: find.byTooltip('Delete'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(db.milestones.length, 2);
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('milestone-m1')),
        matching: find.byTooltip('Delete'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-confirm')));
    await tester.pumpAndSettle();
    expect(db.milestones.length, 1);
    expect(find.text('500+ Tanks built'), findsNothing);
  });

  testWidgets('deleting the last milestone shows the empty message', (
    tester,
  ) async {
    final db = Db()..milestones = [ms('m1', 'Only', 1, 0)];
    await pump(tester, db);
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('milestone-m1')),
        matching: find.byTooltip('Delete'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-confirm')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('no-milestones')), findsOneWidget);
  });

  testWidgets(
    'add a press highlight with a bad link is refused, a good one saved',
    (tester) async {
      final db = Db();
      await pump(tester, db);
      await tester.ensureVisible(find.byKey(const Key('add-press')));
      await tester.tap(find.byKey(const Key('add-press')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('press-title')), 'Featured');
      await tester.enterText(
        find.byKey(const Key('press-url')),
        'javascript:alert(1)',
      );
      await tester.tap(find.byKey(const Key('press-save')));
      await tester.pumpAndSettle();
      expect(find.textContaining('starting with https://'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('press-url')),
        'https://example.com/x',
      );
      await tester.enterText(find.byKey(const Key('press-date')), '2026-02-10');
      await tester.tap(find.byKey(const Key('press-save')));
      await tester.pumpAndSettle();
      expect(db.press.last['title'], 'Featured');
      expect(db.press.last['url'], 'https://example.com/x');
      expect(db.press.last['published_on'], '2026-02-10');
      expect(db.press.last['source'], isNull);
    },
  );

  testWidgets('edit and delete a press highlight', (tester) async {
    final db = Db();
    await pump(tester, db);
    await tester.ensureVisible(find.byKey(const Key('press-p1')));
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('press-p1')),
        matching: find.byTooltip('Edit'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, 'In The Hindu'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('press-title')),
      'Hindu feature',
    );
    await tester.tap(find.byKey(const Key('press-save')));
    await tester.pumpAndSettle();
    expect(find.text('Hindu feature'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('press-p1')),
        matching: find.byTooltip('Delete'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-confirm')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('no-press')), findsOneWidget);
  });

  testWidgets('a save failure is reported and nothing is lost', (tester) async {
    final db = Db()..fail = true;
    await pump(tester, db);
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('milestone-m1')),
        matching: find.byTooltip('Delete'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-confirm')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not save'), findsOneWidget);
    expect(find.text('500+ Tanks built'), findsOneWidget);
  });
}
