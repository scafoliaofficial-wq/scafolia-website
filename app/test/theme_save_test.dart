import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/admin/theme/theme_admin_page.dart';
import 'package:goldfish_aquarium/features/admin/theme/theme_admin_repository.dart';
import 'package:goldfish_aquarium/features/admin/theme/theme_presets.dart';
import 'package:goldfish_aquarium/features/theme/theme_config.dart';
import 'package:goldfish_aquarium/features/theme/theme_provider.dart';
import 'package:goldfish_aquarium/features/theme/theme_repository.dart';
import 'package:material_ui/material_ui.dart';

/// A fake backend: one theme row, a Realtime-like stream every "tab" listens
/// to, and an update call that writes the row and pushes the change.
class Backend {
  Map<String, dynamic> row = {
    'id': 1,
    'theme_name': 'Ocean',
    'primary_color': '#0284C7',
    'primary_hover': '#0369A1',
    'accent_color': '#F59E0B',
    'surface_color': '#FFFFFF',
    'background_color': '#F8FAFC',
    'text_primary': '#0F172A',
  };
  final changes = StreamController<Map<String, dynamic>>.broadcast();
  final updates = <Map<String, dynamic>>[];
  Object? fail;
  int affected = 1;

  ThemeAdminRepository get admin => ThemeAdminRepository((r) async {
    if (fail != null) throw fail!;
    updates.add(r);
    if (affected > 0) {
      row = {...row, ...r};
      changes.add(row);
    }
    return affected;
  });

  List<Override> overrides() => [
    themeRepositoryProvider.overrideWithValue(ThemeRepository(() async => row)),
    themeChangesProvider.overrideWithValue(changes.stream),
    themeAdminRepositoryProvider.overrideWithValue(admin),
  ];
}

Future<void> pumpTab(WidgetTester tester, Backend b) async {
  await tester.binding.setSurfaceSize(const Size(1000, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: b.overrides(),
      child: const MaterialApp(home: Scaffold(body: ThemeAdminPage())),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> save(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('save-theme')));
  await tester.tap(find.byKey(const Key('save-theme')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('save-confirm')));
  await tester.pumpAndSettle();
}

void main() {
  group('ThemeAdminRepository', () {
    test('writes the seven snake_case columns, never the id', () {
      final row = ThemeAdminRepository.toRow(themePresets[1]);
      expect(row.keys.toSet(), {
        'theme_name',
        'primary_color',
        'primary_hover',
        'accent_color',
        'surface_color',
        'background_color',
        'text_primary',
      });
      expect(row['theme_name'], 'Koi');
    });

    test(
      'colors are upper-cased and the name trimmed before sending',
      () async {
        Map<String, dynamic>? sent;
        final r = ThemeAdminRepository((row) async {
          sent = row;
          return 1;
        });
        await r.save(
          ThemeConfig.fallback.copyWith(
            themeName: ' Custom ',
            primaryColor: '#abcdef',
          ),
        );
        expect(sent!['primary_color'], '#ABCDEF');
        expect(sent!['theme_name'], 'Custom');
      },
    );

    test('an invalid color or empty name never reaches the server', () async {
      var called = false;
      final r = ThemeAdminRepository((row) async {
        called = true;
        return 1;
      });
      expect(
        () => r.save(ThemeConfig.fallback.copyWith(primaryColor: 'blue')),
        throwsA(isA<ThemeSaveException>()),
      );
      expect(
        () => r.save(ThemeConfig.fallback.copyWith(themeName: ' ')),
        throwsA(isA<ThemeSaveException>()),
      );
      expect(called, isFalse);
    });

    test('zero changed rows is an error, a thrown error is mapped', () {
      expect(
        () => ThemeAdminRepository((_) async => 0).save(ThemeConfig.fallback),
        throwsA(
          predicate(
            (e) => e is ThemeSaveException && e.message.contains('not saved'),
          ),
        ),
      );
      expect(
        () =>
            ThemeAdminRepository((_) async => throw Exception('x'))
                .save(ThemeConfig.fallback),
        throwsA(
          predicate(
            (e) => e is ThemeSaveException && e.message.contains('connection'),
          ),
        ),
      );
    });
  });

  testWidgets('Save is disabled until something changes', (tester) async {
    await pumpTab(tester, Backend());
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('save-theme')))
          .onPressed,
      isNull,
    );
    await tester.tap(find.byKey(const Key('preset-Koi')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('save-theme')))
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('Save is disabled while a color is invalid', (tester) async {
    await pumpTab(tester, Backend());
    await tester.tap(find.byKey(const Key('preset-Koi')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('hex-accent')), 'nope');
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('save-theme')))
          .onPressed,
      isNull,
    );
  });

  testWidgets('saving asks first; cancelling writes nothing', (tester) async {
    final b = Backend();
    await pumpTab(tester, b);
    await tester.tap(find.byKey(const Key('preset-Koi')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('save-theme')));
    await tester.tap(find.byKey(const Key('save-theme')));
    await tester.pumpAndSettle();
    expect(find.textContaining('every visitor'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(b.updates, isEmpty);
  });

  testWidgets('saving a preset updates the row and the page shows it as live', (
    tester,
  ) async {
    final b = Backend();
    await pumpTab(tester, b);
    await tester.tap(find.byKey(const Key('preset-Koi')));
    await tester.pumpAndSettle();
    await save(tester);
    expect(b.updates.single['theme_name'], 'Koi');
    expect(b.updates.single['primary_color'], '#DC2626');
    expect(find.text('Live site: Koi'), findsOneWidget);
    expect(find.byKey(const Key('discard')), findsNothing);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('save-theme')))
          .onPressed,
      isNull,
    );
  });

  testWidgets('a custom palette is saved as Custom with normalized colors', (
    tester,
  ) async {
    final b = Backend();
    await pumpTab(tester, b);
    await tester.enterText(find.byKey(const Key('hex-background')), 'abcdef');
    await tester.pumpAndSettle();
    await save(tester);
    expect(b.updates.single['theme_name'], 'Custom');
    expect(b.updates.single['background_color'], '#ABCDEF');
    expect(find.text('Live site: Custom'), findsOneWidget);
  });

  testWidgets('a second open tab repaints when the first one saves', (
    tester,
  ) async {
    // Two independent provider scopes, one shared backend: two browser tabs.
    final b = Backend();
    await tester.binding.setSurfaceSize(const Size(1000, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      Column(
        textDirection: TextDirection.ltr,
        children: [
          Expanded(
            child: ProviderScope(
              key: const Key('tab-a'),
              overrides: b.overrides(),
              child: const MaterialApp(home: Scaffold(body: ThemeAdminPage())),
            ),
          ),
          Expanded(
            child: ProviderScope(
              key: const Key('tab-b'),
              overrides: b.overrides(),
              child: const MaterialApp(home: Scaffold(body: ThemeAdminPage())),
            ),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Live site: Ocean'), findsNWidgets(2));

    final tabA = find.byKey(const Key('tab-a'));
    await tester.tap(
      find.descendant(
        of: tabA,
        matching: find.byKey(const Key('preset-Forest')),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.descendant(of: tabA, matching: find.byKey(const Key('save-theme'))),
    );
    await tester.tap(
      find.descendant(of: tabA, matching: find.byKey(const Key('save-theme'))),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save-confirm')));
    await tester.pumpAndSettle();

    // Both tabs now report the saved theme, without any reload.
    expect(find.text('Live site: Forest'), findsNWidgets(2));
  });

  testWidgets('a failed save keeps the draft and says why', (tester) async {
    final b = Backend()..fail = Exception('offline');
    await pumpTab(tester, b);
    await tester.tap(find.byKey(const Key('preset-Koi')));
    await tester.pumpAndSettle();
    await save(tester);
    expect(find.textContaining('Could not save the theme'), findsOneWidget);
    expect(find.text('Koi (not saved yet)'), findsOneWidget);
    expect(find.text('Live site: Ocean'), findsOneWidget);
  });

  testWidgets('a save that changed no rows is reported, not claimed as done', (
    tester,
  ) async {
    final b = Backend()..affected = 0;
    await pumpTab(tester, b);
    await tester.tap(find.byKey(const Key('preset-Koi')));
    await tester.pumpAndSettle();
    await save(tester);
    expect(find.textContaining('not saved'), findsWidgets);
    expect(find.text('Live site: Ocean'), findsOneWidget);
  });
}
