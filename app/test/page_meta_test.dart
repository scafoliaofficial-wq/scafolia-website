import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/core/router.dart';
import 'package:goldfish_aquarium/core/seo/page_meta.dart';
import 'package:goldfish_aquarium/main.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  group('metaForPath', () {
    test('every public page has its own title and a description', () {
      const paths = [
        '/catalog',
        '/portfolio',
        '/amc',
        '/about',
        '/reviews',
        '/contact',
      ];
      final titles = <String>{};
      for (final p in paths) {
        final m = metaForPath(p);
        expect(m.title, isNotEmpty, reason: p);
        expect(
          m.description.length,
          inInclusiveRange(40, maxDescriptionLength),
          reason: p,
        );
        expect(m.noindex, isFalse, reason: p);
        titles.add(m.title);
      }
      expect(titles.length, paths.length, reason: 'titles must differ');
    });

    test('home is just the site name', () {
      expect(metaForPath('/').fullTitle, siteName);
      expect(metaForPath('/').noindex, isFalse);
    });

    test('full title adds the site name', () {
      expect(metaForPath('/catalog').fullTitle, 'Catalog | $siteName');
    });

    test('admin pages, the old cart link and unknown paths are noindex', () {
      for (final p in [
        '/admin',
        '/admin/inventory',
        '/admin/login',
        '/admin/leads/123',
        '/cart',
        '/nope',
        '/adminx',
      ]) {
        expect(metaForPath(p).noindex, isTrue, reason: p);
      }
    });

    test(
      '"/adminx" is not mistaken for the admin area, but is still not found',
      () {
        expect(metaForPath('/adminx').title, 'Page not found');
        expect(metaForPath('/admin/x').title, 'Admin');
      },
    );

    test('a trailing slash is ignored', () {
      expect(metaForPath('/catalog/').title, 'Catalog');
    });

    test('catalog items get a generic title until the item loads', () {
      expect(metaForPath('/catalog/koi-oranda').title, 'Catalog item');
      expect(metaForPath('/catalog/koi-oranda').noindex, isFalse);
    });
  });

  group('customMeta', () {
    test('collapses whitespace in the title', () {
      expect(customMeta(' Oranda \n Goldfish ').title, 'Oranda Goldfish');
    });
    test('clips a long description with an ellipsis', () {
      final m = customMeta('X', description: 'word ' * 100);
      expect(m.description.length, maxDescriptionLength);
      expect(m.description.endsWith('…'), isTrue);
    });
    test('a missing or blank description falls back to the default', () {
      expect(customMeta('X').description, metaForPath('/').description);
      expect(
        customMeta('X', description: '   ').description,
        metaForPath('/').description,
      );
    });
    test('short descriptions are kept as they are', () {
      expect(
        customMeta('X', description: 'Healthy fish').description,
        'Healthy fish',
      );
    });
  });

  group('in the app', () {
    testWidgets('navigating applies the route meta', (tester) async {
      final seen = <PageMeta>[];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...fakeBackendOverrides(),
            pageMetaApplierProvider.overrideWithValue(seen.add),
          ],
          child: const GoldfishApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(seen.last.title, '');
      final c = ProviderScope.containerOf(
        tester.element(find.byType(GoldfishApp)),
      );
      c.read(routerProvider).go('/portfolio');
      await tester.pumpAndSettle();
      expect(seen.last.title, 'Portfolio');
      c.read(routerProvider).go('/admin/login');
      await tester.pumpAndSettle();
      expect(seen.last.noindex, isTrue);
    });

    testWidgets(
      'PageTitle applies its meta after the first frame and on change',
      (tester) async {
        final seen = <PageMeta>[];
        Widget app(String name) => ProviderScope(
          overrides: [pageMetaApplierProvider.overrideWithValue(seen.add)],
          child: MaterialApp(
            home: PageTitle(meta: customMeta(name), child: const Text('body')),
          ),
        );
        await tester.pumpWidget(app('Oranda'));
        await tester.pump();
        expect(seen.map((m) => m.title), ['Oranda']);
        await tester.pumpWidget(app('Ranchu'));
        await tester.pump();
        expect(seen.map((m) => m.title), ['Oranda', 'Ranchu']);
        // Rebuilding with the same meta does not apply it again.
        await tester.pumpWidget(app('Ranchu'));
        await tester.pump();
        expect(seen.length, 2);
      },
    );
  });
}
