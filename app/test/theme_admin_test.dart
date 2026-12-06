import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/admin/theme/contrast.dart';
import 'package:goldfish_aquarium/features/admin/theme/theme_admin_page.dart';
import 'package:goldfish_aquarium/features/admin/theme/theme_presets.dart';
import 'package:goldfish_aquarium/features/theme/build_theme.dart';
import 'package:goldfish_aquarium/features/theme/theme_config.dart';
import 'package:goldfish_aquarium/features/theme/theme_provider.dart';
import 'package:material_ui/material_ui.dart';

/// The live palette most tests start from (the Ocean preset).
const _ocean = ThemeConfig(
  themeName: 'Ocean',
  primaryColor: '#0284C7',
  primaryHover: '#0369A1',
  accentColor: '#F59E0B',
  surfaceColor: '#FFFFFF',
  backgroundColor: '#F8FAFC',
  textPrimary: '#0F172A',
);

Future<void> pump(WidgetTester tester, {ThemeConfig live = _ocean}) async {
  await tester.binding.setSurfaceSize(const Size(1000, 1200));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        themeConfigProvider.overrideWith((ref) => Stream.value(live)),
      ],
      child: const MaterialApp(home: Scaffold(body: ThemeAdminPage())),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('presets', () {
    test('there are exactly the five named ones, in order', () {
      expect(themePresets.map((p) => p.themeName), [
        'Ocean',
        'Koi',
        'Forest',
        'Midnight',
        'Coral',
      ]);
    });
    test('every color is a valid #RRGGBB and the palette builds a theme', () {
      for (final p in themePresets) {
        for (final c in [
          p.primaryColor,
          p.primaryHover,
          p.accentColor,
          p.surfaceColor,
          p.backgroundColor,
          p.textPrimary,
        ]) {
          expect(
            () => parseHexColor(c),
            returnsNormally,
            reason: '${p.themeName} $c',
          );
        }
        expect(() => buildThemeData(p), returnsNormally);
      }
    });
    test('Forest matches the fallback / seed row', () {
      final forest = themePresets.firstWhere((p) => p.themeName == 'Forest');
      expect(sameColors(forest, ThemeConfig.fallback), isTrue);
    });
    test('names and colors are all different', () {
      expect({for (final p in themePresets) p.primaryColor}.length, 5);
    });
    test(
      'presetFor ignores case and the name; unknown palettes are custom',
      () {
        final lower = themePresets.first.copyWith(
          themeName: 'whatever',
          primaryColor: '#0284c7',
        );
        expect(presetFor(lower)?.themeName, 'Ocean');
        expect(presetFor(_ocean.copyWith(primaryColor: '#123456')), isNull);
      },
    );
  });

  testWidgets('shows the live preset, all five cards, and a preview', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('Live site: Ocean'), findsOneWidget);
    for (final n in ['Ocean', 'Koi', 'Forest', 'Midnight', 'Coral']) {
      expect(find.byKey(Key('preset-$n')), findsOneWidget);
    }
    expect(find.byKey(const Key('theme-preview')), findsOneWidget);
    expect(find.byKey(const Key('discard')), findsNothing);
  });

  testWidgets('a custom live palette is reported as Custom', (tester) async {
    await pump(tester, live: _ocean.copyWith(primaryColor: '#123456'));
    expect(find.text('Live site: Custom'), findsOneWidget);
  });

  testWidgets(
    'picking a preset updates the preview, marks it unsaved, and can be discarded',
    (tester) async {
      await pump(tester);
      Color previewBg() =>
          (tester
                      .widget<Container>(find.byKey(const Key('theme-preview')))
                      .decoration
                  as BoxDecoration)
              .color!;
      final before = previewBg();
      await tester.tap(find.byKey(const Key('preset-Midnight')));
      await tester.pumpAndSettle();
      expect(find.text('Midnight (not saved yet)'), findsOneWidget);
      expect(previewBg(), parseHexColor('#0F172A'));
      expect(previewBg(), isNot(before));
      // The live label does not change: nothing was saved.
      expect(find.text('Live site: Ocean'), findsOneWidget);
      await tester.tap(find.byKey(const Key('discard')));
      await tester.pumpAndSettle();
      expect(previewBg(), before);
      expect(find.byKey(const Key('discard')), findsNothing);
    },
  );

  testWidgets('the picked card shows as selected', (tester) async {
    await pump(tester);
    expect(
      find.descendant(
        of: find.byKey(const Key('preset-Ocean')),
        matching: find.byIcon(Icons.check_circle),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('preset-Koi')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('preset-Koi')),
        matching: find.byIcon(Icons.check_circle),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('preset-Ocean')),
        matching: find.byIcon(Icons.check_circle),
      ),
      findsNothing,
    );
  });

  testWidgets('picking the preset that is already live is not a change', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key('preset-Ocean')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('discard')), findsNothing);
  });

  testWidgets(
    'an invalid color shows a message instead of crashing the preview',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ThemePreview(config: _ocean.copyWith(primaryColor: 'blue')),
          ),
        ),
      );
      expect(find.byKey(const Key('preview-invalid')), findsOneWidget);
    },
  );

  group('hex input', () {
    Color previewBg(WidgetTester t) =>
        (t.widget<Container>(find.byKey(const Key('theme-preview'))).decoration
                as BoxDecoration)
            .color!;

    test(
      'normalizeHex accepts with or without #, any case; rejects the rest',
      () {
        expect(normalizeHex('0284c7'), '#0284C7');
        expect(normalizeHex(' #0284c7 '), '#0284C7');
        expect(normalizeHex('#fff'), isNull);
        expect(normalizeHex('#GGGGGG'), isNull);
        expect(normalizeHex('#12345678'), isNull);
        expect(normalizeHex(''), isNull);
      },
    );
    test('validateHex messages', () {
      expect(validateHex(''), contains('Enter a color'));
      expect(validateHex('red'), contains('6 hex digits'));
      expect(validateHex('#112233'), isNull);
    });

    testWidgets('fields start with the live colors', (tester) async {
      await pump(tester);
      expect(find.widgetWithText(TextField, '#0284C7'), findsOneWidget);
      expect(find.widgetWithText(TextField, '#F8FAFC'), findsOneWidget);
    });

    testWidgets(
      'a valid color updates the preview live and makes the palette Custom',
      (tester) async {
        await pump(tester);
        await tester.enterText(
          find.byKey(const Key('hex-background')),
          '#112233',
        );
        await tester.pumpAndSettle();
        expect(previewBg(tester), parseHexColor('#112233'));
        expect(find.text('Custom (not saved yet)'), findsOneWidget);
        expect(find.text('Live site: Ocean'), findsOneWidget);
      },
    );

    testWidgets('lower case and a missing # are accepted', (tester) async {
      await pump(tester);
      await tester.enterText(find.byKey(const Key('hex-background')), 'abcdef');
      await tester.pumpAndSettle();
      expect(previewBg(tester), parseHexColor('#ABCDEF'));
    });

    testWidgets(
      'an invalid color shows an error and keeps the last good color',
      (tester) async {
        await pump(tester);
        await tester.enterText(
          find.byKey(const Key('hex-background')),
          '#112233',
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('hex-background')),
          '#11223',
        );
        await tester.pumpAndSettle();
        expect(find.text('Use 6 hex digits, like #0284C7'), findsOneWidget);
        expect(find.byKey(const Key('hex-errors')), findsOneWidget);
        expect(previewBg(tester), parseHexColor('#112233'));
        // Fixing it clears the error.
        await tester.enterText(
          find.byKey(const Key('hex-background')),
          '#445566',
        );
        await tester.pumpAndSettle();
        expect(find.text('Use 6 hex digits, like #0284C7'), findsNothing);
        expect(find.byKey(const Key('hex-errors')), findsNothing);
        expect(previewBg(tester), parseHexColor('#445566'));
      },
    );

    testWidgets('an empty field is an error, not a crash', (tester) async {
      await pump(tester);
      await tester.enterText(find.byKey(const Key('hex-primary')), '');
      await tester.pumpAndSettle();
      expect(find.text('Enter a color, like #0284C7'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('picking a preset fills the fields and clears errors', (
      tester,
    ) async {
      await pump(tester);
      await tester.enterText(find.byKey(const Key('hex-primary')), 'zzz');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('preset-Koi')));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, '#DC2626'), findsOneWidget);
      expect(find.text('Use 6 hex digits, like #0284C7'), findsNothing);
    });

    testWidgets(
      'typing the exact colors of a preset makes the name that preset again',
      (tester) async {
        await pump(tester);
        await tester.tap(find.byKey(const Key('preset-Koi')));
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(const Key('hex-primary')), '#123456');
        await tester.pumpAndSettle();
        expect(find.text('Custom (not saved yet)'), findsOneWidget);
        await tester.enterText(find.byKey(const Key('hex-primary')), '#dc2626');
        await tester.pumpAndSettle();
        expect(find.text('Koi (not saved yet)'), findsOneWidget);
      },
    );

    testWidgets(
      'discard restores the live colors in the fields and the preview',
      (tester) async {
        await pump(tester);
        final before = previewBg(tester);
        await tester.enterText(
          find.byKey(const Key('hex-background')),
          '#112233',
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('discard')));
        await tester.pumpAndSettle();
        expect(previewBg(tester), before);
        expect(find.widgetWithText(TextField, '#F8FAFC'), findsOneWidget);
      },
    );

    testWidgets('editing back to the live colors is not a change', (
      tester,
    ) async {
      await pump(tester);
      await tester.enterText(
        find.byKey(const Key('hex-background')),
        '#112233',
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('hex-background')),
        '#f8fafc',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('discard')), findsNothing);
    });
  });

  group('contrast', () {
    test(
      'ratio: black on white is 21, same color is 1, order does not matter',
      () {
        expect(
          contrastRatio(const Color(0xFF000000), const Color(0xFFFFFFFF)),
          closeTo(21, 0.01),
        );
        expect(
          contrastRatio(const Color(0xFF123456), const Color(0xFF123456)),
          closeTo(1, 0.001),
        );
        expect(
          contrastRatio(const Color(0xFF0284C7), const Color(0xFFFFFFFF)),
          contrastRatio(const Color(0xFFFFFFFF), const Color(0xFF0284C7)),
        );
      },
    );

    test('known value: #767676 on white is just over 4.5 (the classic AA boundary grey)', () {
      final r = contrastRatio(
        parseHexColor('#767676'),
        const Color(0xFFFFFFFF),
      );
      expect(r, closeTo(4.54, 0.02));
    });

    test('every preset passes all checks', () {
      for (final p in themePresets) {
        for (final c in checkContrast(p)) {
          expect(
            c.passes,
            isTrue,
            reason: '${p.themeName}: ${c.label} ${c.ratioText}',
          );
        }
      }
    });

    test('light grey text on white fails the text checks', () {
      final checks = checkContrast(_ocean.copyWith(textPrimary: '#CCCCCC'));
      expect(checks.where((c) => !c.passes).map((c) => c.label), [
        'Text on background',
        'Text on cards',
      ]);
    });

    test('pale primary on a white card fails the primary check, text checks still pass', () {
      final checks = checkContrast(_ocean.copyWith(primaryColor: '#CCE5F5'));
      expect(checks.where((c) => !c.passes).map((c) => c.label), [
        'Primary on cards',
      ]);
    });

    test(
      'ratio text rounds down so a failing value never shows as the minimum',
      () {
        expect(
          const ContrastCheck(label: 'x', ratio: 4.49, minimum: 4.5).ratioText,
          '4.4:1',
        );
        expect(
          const ContrastCheck(label: 'x', ratio: 4.49, minimum: 4.5).passes,
          isFalse,
        );
      },
    );

    test('unparseable colors are skipped instead of throwing', () {
      final checks = checkContrast(_ocean.copyWith(textPrimary: 'nope'));
      expect(checks.map((c) => c.label), ['Primary on cards']);
    });

    testWidgets('presets show the all-clear', (tester) async {
      await pump(tester);
      expect(find.byKey(const Key('contrast-ok')), findsOneWidget);
      expect(find.byKey(const Key('contrast-warning')), findsNothing);
    });

    testWidgets(
      'a low-contrast edit shows a warning naming the pair and the ratio',
      (tester) async {
        await pump(tester);
        await tester.enterText(find.byKey(const Key('hex-text')), '#CCCCCC');
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('contrast-warning')), findsOneWidget);
        expect(
          find.byKey(const Key('contrast-Text on background')),
          findsOneWidget,
        );
        expect(find.textContaining('needs at least 4.5:1'), findsWidgets);
        expect(find.byKey(const Key('contrast-ok')), findsNothing);
      },
    );

    testWidgets('the primary warning uses the 3:1 minimum', (tester) async {
      await pump(tester);
      await tester.enterText(find.byKey(const Key('hex-primary')), '#CCE5F5');
      await tester.pumpAndSettle();
      expect(find.textContaining('Primary on cards'), findsOneWidget);
      expect(find.textContaining('needs at least 3:1'), findsOneWidget);
    });

    testWidgets('fixing the color clears the warning', (tester) async {
      await pump(tester);
      await tester.enterText(find.byKey(const Key('hex-text')), '#CCCCCC');
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('hex-text')), '#0F172A');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('contrast-warning')), findsNothing);
      expect(find.byKey(const Key('contrast-ok')), findsOneWidget);
    });

    testWidgets('picking a preset after a bad edit clears the warning', (
      tester,
    ) async {
      await pump(tester);
      await tester.enterText(find.byKey(const Key('hex-text')), '#CCCCCC');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('preset-Forest')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('contrast-warning')), findsNothing);
    });
  });
}
