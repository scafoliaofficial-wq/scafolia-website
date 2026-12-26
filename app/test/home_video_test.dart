import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/core/media/file_picker.dart';
import 'package:goldfish_aquarium/core/media/media_repository.dart';
import 'package:goldfish_aquarium/core/media/media_url.dart';
import 'package:goldfish_aquarium/core/media/video_upload.dart';
import 'package:goldfish_aquarium/core/site_info.dart';
import 'package:goldfish_aquarium/features/admin/cms/admin_cms_repository.dart';
import 'package:goldfish_aquarium/features/admin/cms/home_video_admin_page.dart';
import 'package:goldfish_aquarium/features/cms/cms_repository.dart';
import 'package:goldfish_aquarium/features/cms/home_video.dart';
import 'package:material_ui/material_ui.dart';

class FakeBackend implements StorageBackend {
  final uploads = <String>[];

  @override
  Future<void> upload({
    required String bucket,
    required String path,
    required Uint8List bytes,
    required String contentType,
    required int cacheSeconds,
  }) async => uploads.add('$bucket $path $contentType');

  @override
  String publicUrl(String bucket, String path) => 'https://cdn.test/$path';
}

Uint8List mp4([String brand = 'isom']) =>
    Uint8List.fromList([0, 0, 0, 24, ...'ftyp$brand'.codeUnits, 1, 2, 3]);

PickedFile picked({
  String name = 'tank.mp4',
  String mime = 'video/mp4',
  int size = 1000,
  Uint8List? bytes,
}) => PickedFile(
  name: name,
  sizeBytes: size,
  mimeType: mime,
  readBytes: () async => bytes ?? mp4(),
);

Future<Uint8List> fakePoster(Uint8List _) async => Uint8List.fromList([9, 9]);

const customRow = {
  'id': 1,
  'video_path': 'home/00112233445566aa.mp4',
  'poster_path': 'home/00112233445566bb.jpg',
  'caption': 'Our shop tank',
};

void main() {
  group('HomeVideo', () {
    test('no row, or an untouched row, is the built-in video', () {
      for (final row in [
        null,
        <String, dynamic>{'id': 1},
      ]) {
        final v = HomeVideo.fromRow(row);
        expect(v.isCustom, isFalse);
        expect(v.videoPath, SiteInfo.tankVideo);
        expect(v.caption, defaultHomeVideoCaption);
        expect(v.toRow(), {
          'id': 1,
          'video_path': null,
          'poster_path': null,
          'caption': null,
        });
      }
    });

    test('an uploaded video round-trips', () {
      expect(HomeVideo.fromRow(customRow).toRow(), customRow);
    });

    test('an uploaded video never inherits the built-in caption', () {
      final v = HomeVideo.fromRow({...customRow, 'caption': null});
      expect(v.caption, '');
      expect(v.semanticLabel, isNotEmpty);
    });

    test('the public site falls back when the settings cannot load', () async {
      final repo = CmsRepository(
        (_, {publishedOnly = false}) async => throw StateError('offline'),
      );
      expect((await repo.homeVideo()).videoPath, SiteInfo.tankVideo);
    });
  });

  group('uploadVideo', () {
    late FakeBackend backend;
    setUp(() => backend = FakeBackend());

    Future<UploadedVideo> run(PickedFile f) => uploadVideo(
      f,
      repository: MediaRepository(backend),
      folder: 'home',
      capturePoster: fakePoster,
    );

    test(
      'stores the video and its cover at paths the database accepts',
      () async {
        final up = await run(picked());
        expect(up.videoPath, matches(RegExp(r'^home/[0-9a-f]{16}\.mp4$')));
        expect(up.posterPath, matches(RegExp(r'^home/[0-9a-f]{16}\.jpg$')));
        expect(backend.uploads, [
          'public-media ${up.posterPath} image/jpeg',
          'public-media ${up.videoPath} video/mp4',
        ]);
      },
    );

    test('refuses wrong, empty, oversized and disguised files', () async {
      final bad = [
        picked(name: 'a.mov', mime: 'video/quicktime'),
        picked(name: 'a.webm', mime: ''),
        picked(size: 0),
        picked(size: 25 * 1024 * 1024 + 1),
        picked(bytes: Uint8List.fromList('MZ not a video at all'.codeUnits)),
        picked(bytes: mp4('qt  ')),
      ];
      for (final f in bad) {
        await expectLater(run(f), throwsA(isA<VideoValidationException>()));
      }
      expect(backend.uploads, isEmpty);
    });
  });

  group('HomeVideoAdminPage', () {
    late List<Map<String, dynamic>> saved;
    late bool failSave;

    Future<void> pump(
      WidgetTester tester, {
      Map<String, dynamic>? row,
      bool failLoad = false,
      PickedFile? file,
    }) async {
      saved = [];
      failSave = false;
      tester.view.physicalSize = const Size(1000, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            adminCmsRepositoryProvider.overrideWithValue(
              AdminCmsRepository(
                fetchHomeVideo: () async =>
                    failLoad ? throw StateError('offline') : row,
                upsertHomeVideo: (r) async {
                  if (failSave) throw StateError('offline');
                  saved.add(r);
                },
              ),
            ),
            mediaRepositoryProvider.overrideWithValue(
              MediaRepository(FakeBackend()),
            ),
            mediaUrlProvider.overrideWithValue((p) => 'https://cdn.test/$p'),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: HomeVideoAdminPage(
                videoPicker: () async => file ?? picked(),
                capturePoster: fakePoster,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    Future<void> tap(WidgetTester tester, String key) async {
      await tester.tap(find.byKey(Key(key)));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('an upload goes live only on Save', (tester) async {
      await pump(tester);
      await tap(tester, 'upload-video');
      expect(saved, isEmpty);
      expect(find.textContaining('Not on the website yet'), findsOneWidget);

      await tap(tester, 'save-video');
      expect(saved.single['video_path'], startsWith('home/'));
      expect(saved.single['poster_path'], endsWith('.jpg'));
      expect(saved.single['caption'], '');
      expect(find.text('Home page video saved.'), findsOneWidget);
    });

    testWidgets('a bad file is explained and changes nothing', (tester) async {
      await pump(
        tester,
        file: picked(name: 'a.mov', mime: 'video/quicktime'),
      );
      await tap(tester, 'upload-video');
      expect(find.textContaining('choose an MP4'), findsOneWidget);
      expect(find.textContaining('Not on the website yet'), findsNothing);
    });

    testWidgets('a failed load shows no form to save', (tester) async {
      await pump(tester, failLoad: true);
      expect(find.text('Could not load the video settings.'), findsOneWidget);
      expect(find.byKey(const Key('save-video')), findsNothing);
    });

    testWidgets('a failed save keeps the edit', (tester) async {
      await pump(tester, row: customRow);
      failSave = true;
      await tester.enterText(
        find.byKey(const Key('video-caption')),
        'New words',
      );
      await tester.pump();
      await tap(tester, 'save-video');
      expect(find.textContaining('Could not save'), findsOneWidget);
      expect(find.text('New words'), findsOneWidget);
    });

    testWidgets('going back to the original asks first', (tester) async {
      await pump(tester, row: customRow);
      await tap(tester, 'reset-video');
      expect(saved, isEmpty);
      await tap(tester, 'reset-confirm');
      expect(saved.single['video_path'], isNull);
      expect(saved.single['caption'], isNull);
      expect(find.byKey(const Key('reset-video')), findsNothing);
    });
  });
}
