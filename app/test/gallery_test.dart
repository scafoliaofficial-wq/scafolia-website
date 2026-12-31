import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/gallery/gallery_items.dart';
import 'package:goldfish_aquarium/features/gallery/gallery_models.dart';
import 'package:goldfish_aquarium/features/gallery/gallery_page.dart';
import 'package:goldfish_aquarium/features/gallery/gallery_viewer.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  test('every listed picture and video ships with the site', () {
    for (final g in galleryItems) {
      for (final path in [g.image, g.thumbnail, ?g.video]) {
        expect(File('web/$path').existsSync(), isTrue, reason: path);
      }
      expect(g.caption, isNotEmpty);
    }
    expect({for (final g in galleryItems) g.name}.length, galleryItems.length);
  });

  test('columns keep every item once and fill evenly', () {
    final cols = galleryColumns(galleryItems, 4);
    expect(cols.expand((c) => c).toSet().length, galleryItems.length);
    expect(cols.map((c) => c.first), [0, 1, 2, 3]);
  });

  // Without rows, loading fails, so the pictures shipped with the site show.
  Future<void> pump(
    WidgetTester tester,
    double width, {
    List<Map<String, dynamic>>? rows,
  }) async {
    tester.view.physicalSize = Size(width, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: fakeBackendOverrides(
          cmsFetch: (table, {publishedOnly = false}) async =>
              rows ?? (throw Exception('offline')),
        ),
        child: const MaterialApp(home: Scaffold(body: GalleryPage())),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  for (final width in [360.0, 800.0, 1280.0]) {
    testWidgets('lays out at width $width', (tester) async {
      await pump(tester, width);
      expect(find.byType(GalleryTile), findsNWidgets(24));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('shows what the admin saved, in that order', (tester) async {
    Map<String, dynamic> row(String id, String caption, {String? video}) => {
      'id': id,
      'category': 'fish',
      'caption': caption,
      'image_path': 'gallery/$id.webp',
      'thumb_path': null,
      'video_path': video,
      'ratio': 1,
      'sort_order': 0,
    };
    await pump(
      tester,
      1280,
      rows: [
        row('a', 'New betta'),
        row('b', '', video: 'gallery/b.mp4'),
      ],
    );
    final tiles = tester.widgetList<GalleryTile>(find.byType(GalleryTile));
    expect(tiles.map((t) => t.items[t.index].name), ['a', 'b']);
    expect(tiles.last.items[1].isVideo, isTrue);
    expect(tiles.last.items[1].label, 'Fish & shrimp');
  });

  testWidgets('an emptied gallery says so', (tester) async {
    await pump(tester, 1280, rows: []);
    expect(find.byType(GalleryTile), findsNothing);
    expect(find.textContaining('on their way'), findsOneWidget);
  });

  testWidgets('the Videos filter shows only videos', (tester) async {
    await pump(tester, 1280);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Videos'));
    await tester.pump();
    expect(
      find.byType(GalleryTile),
      findsNWidgets(galleryItems.where((g) => g.isVideo).length),
    );
  });

  testWidgets('the viewer moves with buttons and keys, then closes', (
    tester,
  ) async {
    await pump(tester, 1280);
    await tester.tap(find.byType(GalleryTile).first);
    await tester.pump(const Duration(milliseconds: 400));
    final total = galleryItems.length;
    expect(find.text('1 of $total'), findsOneWidget);
    await tester.tap(find.byTooltip('Next'));
    await tester.pump();
    expect(find.text('2 of $total'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(find.text('1 of $total'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(GalleryViewer), findsNothing);
  });
}
