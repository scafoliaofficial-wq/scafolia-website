import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/core/seo/page_meta.dart';
import 'package:goldfish_aquarium/core/text/site_text.dart';
import 'package:goldfish_aquarium/core/text/site_text_entries.dart';
import 'package:goldfish_aquarium/core/text/site_text_repository.dart';
import 'package:goldfish_aquarium/features/admin/admin_shell.dart';
import 'package:goldfish_aquarium/features/admin/cms/site_text_admin_page.dart';
import 'package:goldfish_aquarium/features/leads/inquiry_models.dart';
import 'package:goldfish_aquarium/features/site/page_layout.dart';
import 'package:goldfish_aquarium/features/whatsapp/whatsapp_link_builder.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  tearDown(() => siteText.apply(const {}));

  group('registry', () {
    final entries = [for (final g in siteTextGroups) ...g.entries];

    test('keys are unique and accepted by the database', () {
      expect(siteTextByKey.length, entries.length);
      final format = RegExp(r'^[a-z0-9_]+(\.[a-z0-9_-]+)+$');
      for (final e in entries) {
        expect(format.hasMatch(e.key), isTrue, reason: e.key);
        expect(e.key.length, lessThanOrEqualTo(100));
        expect(e.validate(e.original), isNull, reason: e.key);
      }
    });
  });

  group('tx', () {
    test('shows the original until changed, then the change', () {
      expect(tx('nav.home'), 'Home');
      siteText.apply({'nav.home': 'Start', 'gone.key': 'x'});
      expect(tx('nav.home'), 'Start');
      expect(siteText.changes, {'nav.home': 'Start'});
    });

    test('fills in values and leaves unknown brackets alone', () {
      siteText.apply({'amc.message': 'About {plan} {other}'});
      expect(tx('amc.message', {'plan': 'Gold'}), 'About Gold {other}');
    });

    test('service wording changes, the stored value does not', () {
      siteText.apply({'service.general': 'Something else'});
      expect(ServiceCategory.general.label, 'Something else');
      expect(ServiceCategory.general.dbValue, 'General');
    });

    test('page titles follow the wording', () {
      siteText.apply({'brand.name': 'Leafy', 'seo.about.title': 'Who we are'});
      expect(metaForPath('/about').fullTitle, 'Who we are | Leafy');
    });

    test('the admin menu keeps its own labels', () {
      siteText.apply({'nav.reviews': 'Kind words'});
      expect(adminDestinations.first.label, 'Dashboard');
      expect(adminDestinations.map((d) => d.label), contains('Reviews'));
    });

    test('the WhatsApp number can be changed while the site is open', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      siteText.apply({'brand.whatsapp_number': '+91 11111 11111'});
      expect(c.read(whatsAppLinkBuilderProvider).phone, '911111111111');
      siteText.apply({'brand.whatsapp_number': '+91 22222 22222'});
      expect(c.read(whatsAppLinkBuilderProvider).phone, '912222222222');
    });

    test('a failed load keeps the original wording', () async {
      await loadSiteText(
        SiteTextRepository(fetch: () async => throw StateError('offline')),
      );
      expect(tx('nav.home'), 'Home');
    });
  });

  test('links and phone numbers are checked', () {
    final link = siteTextByKey['brand.instagram_url']!;
    expect(link.validate('javascript:alert(1)'), isNotNull);
    expect(link.validate('https://example.com/x'), isNull);
    final phone = siteTextByKey['brand.whatsapp_number']!;
    expect(phone.validate('call me'), isNotNull);
    expect(phone.validate(''), isNull);
    expect(siteTextByKey['nav.home']!.validate('  '), isNotNull);
  });

  testWidgets('a change redraws const widgets and open dialogs, and keeps '
      'typed text', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => SiteTextScope(child: child!),
        home: const Scaffold(
          body: Column(children: [_ConstLabel(), TextField()]),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'typed');
    showDialog<void>(
      context: tester.element(find.byType(TextField)),
      builder: (_) => const Dialog(child: _ConstLabel()),
    );
    await tester.pumpAndSettle();
    siteText.apply({'nav.home': 'Start'});
    await tester.pump();
    expect(find.text('Start'), findsNWidgets(2));
    expect(find.text('typed'), findsOneWidget);
  });

  testWidgets('an emptied small line and introduction take no room', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SectionHeading(eyebrow: '', title: 'T'),
      ),
    );
    expect(find.byType(Eyebrow), findsNothing);
  });

  group('admin page', () {
    late Map<String, String> db;
    var fail = false;

    Future<void> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            siteTextRepositoryProvider.overrideWithValue(
              SiteTextRepository(
                fetch: () async => [
                  for (final e in db.entries) {'key': e.key, 'value': e.value},
                ],
                upsert: (rows) async {
                  if (fail) throw StateError('offline');
                  for (final r in rows) {
                    db[r['key'] as String] = r['value'] as String;
                  }
                },
                delete: (keys) async => keys.forEach(db.remove),
              ),
            ),
          ],
          child: MaterialApp(
            builder: (context, child) => SiteTextScope(child: child!),
            home: const Scaffold(body: SiteTextAdminPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> search(WidgetTester tester, String q) async {
      await tester.enterText(find.byKey(const Key('text-search')), q);
      await tester.pumpAndSettle();
    }

    setUp(() {
      db = {};
      fail = false;
    });

    testWidgets('find a text by its words, change it, publish it', (
      tester,
    ) async {
      await open(tester);
      expect(find.byKey(const Key('publish-text')), findsNothing);
      await search(tester, 'inspire peace');
      final field = find.byKey(const Key('text-home.hero.title'));
      await tester.enterText(field, ' Green rooms. ');
      await tester.pumpAndSettle();
      expect(find.text('1 change not on the website yet'), findsOneWidget);
      expect(tx('home.hero.title'), contains('inspire peace'));

      await tester.tap(find.byKey(const Key('publish-text')));
      await tester.pumpAndSettle();
      expect(db, {'home.hero.title': 'Green rooms.'});
      expect(tx('home.hero.title'), 'Green rooms.');
      expect(find.byKey(const Key('publish-text')), findsNothing);
    });

    testWidgets('going back to the original removes the saved row', (
      tester,
    ) async {
      db = {'nav.home': 'Start'};
      await open(tester);
      await search(tester, 'nav.home');
      await tester.tap(find.byKey(const Key('original-nav.home')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('publish-text')));
      await tester.pumpAndSettle();
      expect(db, isEmpty);
    });

    testWidgets('an empty required text is not published', (tester) async {
      await open(tester);
      await search(tester, 'nav.home');
      await tester.enterText(find.byKey(const Key('text-nav.home')), '');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('publish-text')));
      await tester.pumpAndSettle();
      expect(db, isEmpty);
      expect(find.textContaining('cannot be empty'), findsWidgets);
    });

    testWidgets('a failed publish keeps what was typed', (tester) async {
      fail = true;
      await open(tester);
      await search(tester, 'nav.home');
      await tester.enterText(find.byKey(const Key('text-nav.home')), 'Start');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('publish-text')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Could not publish'), findsOneWidget);
      expect(find.text('Start'), findsOneWidget);
      expect(tx('nav.home'), 'Home');
    });

    testWidgets('every section opens without errors', (tester) async {
      await open(tester);
      for (final g in siteTextGroups) {
        final tile = find.text(g.title);
        await tester.ensureVisible(tile);
        await tester.pumpAndSettle();
        await tester.tap(tile);
        await tester.pumpAndSettle();
        expect(
          find.byKey(Key('text-${g.entries.first.key}')),
          findsOneWidget,
          reason: g.title,
        );
        await tester.tap(find.text(g.title));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    });
  });
}

class _ConstLabel extends StatelessWidget {
  const _ConstLabel();
  @override
  Widget build(BuildContext context) => Text(tx('nav.home'));
}
