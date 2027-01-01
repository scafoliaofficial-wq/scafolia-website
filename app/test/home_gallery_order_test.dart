import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/core/media/media_url.dart';
import 'package:goldfish_aquarium/core/supabase_client.dart';
import 'package:goldfish_aquarium/features/admin/cms/gallery_admin_page.dart';
import 'package:goldfish_aquarium/features/gallery/gallery_viewer.dart';
import 'package:goldfish_aquarium/features/home/home_page.dart';
import 'package:goldfish_aquarium/shared/app_network_image.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

import 'helpers.dart';

/// "From our tanks" on the home page follows the order saved in the admin.
/// The real admin and public queries run against one small fake table.
void main() {
  // Includes pictures the home page once put first, whatever was saved.
  const files = {
    'A': 'tetras-red-stems',
    'B': 'dutch-colour-bed',
    'C': 'copperband',
    'D': 'vertical-vivarium',
    'E': 'pink-stems',
    'F': 'open-water',
    'G': 'red-shrimp',
    'H': 'rock-ledge',
    'I': 'blue-rams',
    'J': 'discus-portrait',
  };
  late List<Map<String, dynamic>> table;
  late SupabaseClient client;

  setUp(() {
    var place = 0;
    table = [
      for (final MapEntry(key: id, value: file) in files.entries)
        {
          'id': id,
          'category': 'fish',
          'caption': 'Photo $id',
          'image_path': 'brand/gallery/$file.webp',
          'thumb_path': 'brand/gallery/$file-s.webp',
          'video_path': null,
          'ratio': 0.75,
          'sort_order': place++,
        },
    ].reversed.toList(); // the database promises no order of its own
  });

  /// Sorts and updates the way the database does; other tables are empty.
  Future<http.Response> answer(http.Request request) async {
    final query = request.url.queryParameters;
    var body = <Map<String, dynamic>>[];
    if (request.url.path.endsWith('/gallery_items')) {
      if (request.method == 'PATCH') {
        final id = query['id']!.replaceFirst('eq.', '');
        table
            .firstWhere((r) => r['id'] == id)
            .addAll(jsonDecode(request.body) as Map<String, dynamic>);
        body = [
          {'id': id},
        ];
      } else {
        final keys = [
          for (final k in (query['order'] ?? '').split(','))
            if (k.isNotEmpty) k.split('.'),
        ];
        body = [...table]
          ..sort((a, b) {
            for (final k in keys) {
              final by = (a[k[0]] as Comparable).compareTo(b[k[0]]);
              if (by != 0) return k[1] == 'desc' ? -by : by;
            }
            return 0;
          });
      }
    }
    return http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json'},
      request: request,
    );
  }

  // Made out here: inside a widget test its timers would run on a fake clock.
  setUp(
    () => client = SupabaseClient(
      'https://example.supabase.co',
      'test-key',
      httpClient: MockClient(answer),
    ),
  );
  tearDown(() => client.dispose());

  /// Opens [page] with nothing kept from before, as a browser reload does.
  Future<void> load(WidgetTester tester, Widget page, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          supabaseClientProvider.overrideWithValue(client),
          mediaUrlProvider.overrideWithValue((p) => 'https://cdn.test/$p'),
        ],
        child: MaterialApp(home: Scaffold(body: page)),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// The photos by where they are painted: rows from the top, each from the
  /// left.
  List<List<String>> painted(WidgetTester tester) {
    final tiles = find.byType(GalleryTile);
    final placed = [
      for (var i = 0; i < tiles.evaluate().length; i++)
        (
          id: () {
            final t = tester.widget<GalleryTile>(tiles.at(i));
            return t.items[t.index].name;
          }(),
          at: tester.getRect(tiles.at(i)),
        ),
    ];
    final tops = {for (final p in placed) p.at.top}.toList()..sort();
    return [
      for (final top in tops)
        [
          for (final p
              in placed.where((p) => p.at.top == top).toList()
                ..sort((a, b) => a.at.left.compareTo(b.at.left)))
            p.id,
        ],
    ];
  }

  for (final (name, size, before, after) in [
    (
      'phone',
      const Size(390, 844),
      ['AB', 'CD', 'EF', 'GH'],
      ['AD', 'BC', 'EF', 'GH'],
    ),
    (
      'portrait tablet',
      const Size(768, 1024),
      ['ABCD', 'EFGH'],
      ['ADBC', 'EFGH'],
    ),
    (
      'landscape tablet',
      const Size(1180, 820),
      ['ABCD', 'EFGH'],
      ['ADBC', 'EFGH'],
    ),
    ('desktop', const Size(1440, 900), ['ABCD', 'EFGH'], ['ADBC', 'EFGH']),
  ]) {
    testWidgets('a move saved in the admin shows on the home page: $name', (
      tester,
    ) async {
      await load(tester, const HomePage(), size);
      expect(painted(tester).map((r) => r.join()), before);

      await load(tester, const GalleryAdminPage(), size);
      double top(String id) =>
          tester.getTopLeft(find.byKey(Key('gallery-$id'))).dy;
      await dragRow(
        tester,
        find.byKey(const Key('gallery-D')),
        top('B') - top('D'),
      );
      await load(tester, const GalleryAdminPage(), size);
      expect(top('A'), lessThan(top('D')));
      expect(top('D'), lessThan(top('B')));
      expect(top('B'), lessThan(top('C')));

      await load(tester, const HomePage(), size);
      expect(painted(tester).map((r) => r.join()), after);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a new upload goes first, and a tile opens its own photo', (
    tester,
  ) async {
    table.add({
      ...table.first,
      'id': 'new',
      'caption': 'Photo new',
      'image_path': 'gallery/0123456789abcdef.webp',
      'thumb_path': null,
      'sort_order': -1,
    });
    await load(tester, const HomePage(), const Size(1180, 820));
    expect(painted(tester), [
      ['new', 'A', 'B', 'C'],
      ['D', 'E', 'F', 'G'],
    ]);

    final tile = find.byType(GalleryTile).at(3);
    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<AppNetworkImage>(
            find.descendant(of: tile, matching: find.byType(AppNetworkImage)),
          )
          .url,
      'https://cdn.test/brand/gallery/copperband-s.webp',
    );
    await tester.tap(tile);
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.descendant(
        of: find.byType(GalleryViewer),
        matching: find.text('Photo C'),
      ),
      findsOneWidget,
    );
  });
}
