import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/core/media/file_picker.dart';
import 'package:goldfish_aquarium/core/media/media_repository.dart';
import 'package:goldfish_aquarium/core/media/media_url.dart';
import 'package:goldfish_aquarium/features/admin/cms/admin_cms_repository.dart';
import 'package:goldfish_aquarium/features/admin/cms/hero_admin_page.dart';
import 'package:goldfish_aquarium/features/cms/cms_repository.dart';
import 'package:goldfish_aquarium/features/cms/home_hero.dart';
import 'package:material_ui/material_ui.dart';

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

const photo = HeroMedia(image: 'hero/00112233445566aa.webp');
const video = HeroMedia(
  image: 'hero/00112233445566bb.jpg',
  video: 'hero/00112233445566cc.mp4',
);

void main() {
  test('nothing set shows the original photos', () {
    final h = HomeHero.fromRow(null);
    expect(h.mediaFor(phone: false), HomeHero.originalWide);
    expect(h.mediaFor(phone: true), HomeHero.originalTall);
  });

  test('phones use the computer choice until they have their own', () {
    expect(const HomeHero(wide: photo).mediaFor(phone: true), photo);
    const both = HomeHero(wide: photo, tall: video);
    expect(both.mediaFor(phone: true), video);
    expect(both.mediaFor(phone: false), photo);
    expect(
      const HomeHero(tall: video).mediaFor(phone: false),
      HomeHero.originalWide,
    );
  });

  test('survives saving and loading', () {
    const h = HomeHero(wide: photo, tall: video);
    expect(HomeHero.fromRow(h.toRow()), h);
  });

  test('a failed load falls back to the original', () async {
    final repo = CmsRepository(
      (_, {publishedOnly = false}) async => throw StateError('offline'),
    );
    expect(await repo.homeHero(), const HomeHero());
  });

  testWidgets('a video goes live on Save and can be taken off again', (
    tester,
  ) async {
    final saved = <Map<String, dynamic>>[];
    tester.view.physicalSize = const Size(1000, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminCmsRepositoryProvider.overrideWithValue(
            AdminCmsRepository(
              fetchHomeHero: () async => null,
              upsertHomeHero: (r) async => saved.add(r),
            ),
          ),
          mediaRepositoryProvider.overrideWithValue(
            MediaRepository(_Backend()),
          ),
          mediaUrlProvider.overrideWithValue((p) => 'https://cdn.test/$p'),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: HeroAdminPage(
              videoPicker: () async => PickedFile(
                name: 'a.mp4',
                sizeBytes: 15,
                mimeType: 'video/mp4',
                readBytes: () async => Uint8List.fromList([
                  0, 0, 0, 24, //
                  ...'ftypisom'.codeUnits, 1, 2, 3,
                ]),
              ),
              capturePoster: (_) async => Uint8List.fromList([9, 9]),
            ),
          ),
        ),
      ),
    );
    Future<void> settle() async {
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await settle();
    await tester.tap(find.byKey(const Key('hero-video-computer')));
    await settle();
    expect(saved, isEmpty);
    expect(find.text('Showing your video'), findsOneWidget);
    expect(find.text('Showing the same as computers'), findsOneWidget);

    await tester.tap(find.byKey(const Key('save-hero')));
    await settle();
    expect(saved.single['wide_video'], startsWith('hero/'));
    expect(saved.single['wide_image'], endsWith('.jpg'));
    expect(saved.single['tall_image'], isNull);

    await tester.tap(find.byKey(const Key('hero-clear-computer')));
    await settle();
    await tester.tap(find.byKey(const Key('save-hero')));
    await settle();
    expect(saved.last['wide_image'], isNull);
  });
}
