import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/core/media/media_url.dart';
import 'package:goldfish_aquarium/core/router.dart';
import 'package:goldfish_aquarium/features/admin/campaigns/campaign_draft.dart';
import 'package:goldfish_aquarium/features/admin/campaigns/campaign_editor_page.dart';
import 'package:goldfish_aquarium/features/admin/cms/admin_cms_repository.dart';
import 'package:goldfish_aquarium/features/campaigns/campaign.dart';
import 'package:goldfish_aquarium/features/campaigns/campaign_page.dart';
import 'package:goldfish_aquarium/features/campaigns/campaign_providers.dart';
import 'package:goldfish_aquarium/features/leads/inquiry_repository.dart';
import 'package:goldfish_aquarium/main.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

final now = DateTime.utc(2027, 1, 10, 6); // 11:30 in India

Map<String, dynamic> offerRow([Map<String, dynamic> over = const {}]) => {
  'id': 'c1',
  'slug': 'new-year',
  'design': 'offer',
  'name': 'New year',
  'title': 'New year, new tank.',
  'body': 'Book a build this January.',
  'offer_line': '15% off until 31 January',
  'tag_label': '15% off',
  'button': 'Claim the offer',
  'image_path': 'brand/gallery/night-garden.webp',
  'service_category': 'Custom Aquascape Build',
  'starts_on': '2027-01-01',
  'ends_on': '2027-01-31',
  'is_published': true,
  'show_tag': true,
  'show_hero': false,
  'show_strip': false,
  'show_band': false,
  'show_popup': false,
  'points': [
    {'title': 'A layout drawn for you', 'text': 'Before you pay.'},
  ],
  'options': [
    {
      'name': 'Desk nano',
      'note': '30 cm',
      'price': 12000,
      'offer_price': 10200,
    },
    {'name': 'Living room', 'note': '60 cm', 'price': 38000},
  ],
  'visits_from': null,
  'visits_to': null,
  'full_days': <String>[],
  'sort_order': 0,
  ...over,
};

final bookingRow = offerRow({
  'design': 'booking',
  'slug': 'summer',
  'name': 'Summer visits',
  'service_category': 'Maintenance/AMC',
  'options': <Map<String, dynamic>>[],
  'visits_from': '2027-01-08',
  'visits_to': '2027-01-16',
  'full_days': ['2027-01-13'],
});

Future<(ProviderContainer, List<Map<String, dynamic>>)> pumpSite(
  WidgetTester tester,
  List<Map<String, dynamic>> campaigns, {
  Size size = const Size(420, 1000),
  String? path,
}) async {
  final leads = <Map<String, dynamic>>[];
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...fakeBackendOverrides(
          cmsFetch: (table, {publishedOnly = false}) async =>
              table == 'campaigns' ? campaigns : [],
        ),
        campaignClockProvider.overrideWithValue(() => now),
        inquiryRepositoryProvider.overrideWithValue(
          InquiryRepository((row) async => leads.add(row)),
        ),
      ],
      child: const GoldfishApp(),
    ),
  );
  await tester.pumpAndSettle();
  final c = ProviderScope.containerOf(tester.element(find.byType(GoldfishApp)));
  if (path != null) {
    c.read(routerProvider).go(path);
    await tester.pumpAndSettle();
  }
  return (c, leads);
}

final tag = find.byKey(const Key('campaign-tag'));
final card = find.byKey(const Key('campaign-card'));

Future<void> tapOn(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  group('Campaign', () {
    Campaign at([Map<String, dynamic> o = const {}]) =>
        Campaign.fromRow(offerRow(o));

    test('runs for whole days in India, first and last included', () {
      final c = at();
      // 31 December 23:59 and 1 January 00:00 in India.
      expect(c.isLiveAt(DateTime.utc(2026, 12, 31, 18, 29)), isFalse);
      expect(c.isLiveAt(DateTime.utc(2026, 12, 31, 18, 30)), isTrue);
      // 31 January 23:59 and 1 February 00:00.
      expect(c.isLiveAt(DateTime.utc(2027, 1, 31, 18, 29)), isTrue);
      expect(c.isLiveAt(DateTime.utc(2027, 1, 31, 18, 30)), isFalse);
      expect(c.endsAt, DateTime.utc(2027, 1, 31, 18, 30));
    });

    test('status', () {
      expect(at({'is_published': false}).statusAt(now), CampaignStatus.draft);
      expect(
        at({'starts_on': '2027-01-11'}).statusAt(now),
        CampaignStatus.scheduled,
      );
      expect(at({'ends_on': '2027-01-09'}).statusAt(now), CampaignStatus.ended);
    });

    test('survives saving and loading', () {
      for (final row in [offerRow(), bookingRow]) {
        final c = Campaign.fromRow(row);
        final again = Campaign.fromRow({...c.toRow(), 'id': c.id});
        expect(again.toRow(), c.toRow());
        expect(c.toRow()['ends_on'], '2027-01-31');
      }
    });

    test('open days leave out Sundays, full days and days gone by', () {
      final c = Campaign.fromRow(bookingRow);
      expect(c.visitDays.map((d) => d.day), [8, 9, 11, 12, 13, 14, 15, 16]);
      expect(c.openDaysAt(now).map((d) => d.day), [11, 12, 14, 15, 16]);
    });
  });

  group('admin text fields', () {
    test('page address from the name, never one already taken', () {
      expect(campaignSlug('New year, new tank!', []), 'new-year-new-tank');
      expect(campaignSlug('Sale', ['sale', 'sale-2']), 'sale-3');
      expect(campaignSlug('नया साल', []), 'offer');
      expect(campaignSlug('a' * 49 + ' bcd', []).length, lessThanOrEqualTo(50));
    });

    test('choices read and write back the same', () {
      const text = 'Desk nano | 30 cm | ₹12,000 | 10200\nNot sure';
      expect(validateOptions(text), isNull);
      final o = parseOptions(text);
      expect((o[0].price, o[0].offerPrice, o[1].note), (12000, 10200, ''));
      expect(formatOptions(o), 'Desk nano | 30 cm | 12000 | 10200\nNot sure');
    });

    test('mistakes in choices are named', () {
      expect(validateOptions('Nano | | abc'), contains('not a price'));
      expect(validateOptions('Nano | | 100 | 100'), contains('must be lower'));
      expect(validateOptions('Nano | | | 90'), contains('usual price'));
      expect(validateOptions(' | note'), contains('name'));
      expect(validatePoints('| text only'), contains('title'));
    });
  });

  group('hanging tag', () {
    testWidgets('shows on every public page but not on its own', (
      tester,
    ) async {
      final (c, _) = await pumpSite(tester, [offerRow()]);
      for (final p in [
        '/',
        '/catalog',
        '/portfolio',
        '/gallery',
        '/amc',
        '/about',
        '/reviews',
        '/contact',
      ]) {
        c.read(routerProvider).go(p);
        await tester.pumpAndSettle();
        expect(tag, findsOneWidget, reason: p);
      }
      c.read(routerProvider).go('/offers/new-year');
      await tester.pumpAndSettle();
      expect(tag, findsNothing);
      c.read(routerProvider).go('/admin');
      await tester.pumpAndSettle();
      expect(tag, findsNothing);
    });

    testWidgets('opens a card that leads to the page', (tester) async {
      await pumpSite(tester, [offerRow()]);
      await tester.tap(tag);
      await tester.pumpAndSettle();
      expect(card, findsOneWidget);
      expect(tag, findsNothing);
      expect(find.text('22 days left'), findsOneWidget);
      await tester.tap(
        find.descendant(of: card, matching: find.text('Claim the offer')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CampaignPage), findsOneWidget);
      expect(card, findsNothing);
    });

    testWidgets('closes back to the tag, and hides for good', (tester) async {
      final (c, _) = await pumpSite(tester, [offerRow()]);
      await tester.tap(tag);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('campaign-close')));
      await tester.pumpAndSettle();
      expect(tag, findsOneWidget);
      await tester.tap(tag);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('campaign-hide')));
      await tester.pumpAndSettle();
      expect(tag, findsNothing);
      expect(card, findsNothing);
      c.read(routerProvider).go('/gallery');
      await tester.pumpAndSettle();
      expect(tag, findsNothing);
    });

    testWidgets('nothing for drafts, other dates or a failed load', (
      tester,
    ) async {
      await pumpSite(tester, [
        offerRow({'is_published': false}),
        offerRow({'id': 'c2', 'starts_on': '2027-01-11'}),
        offerRow({'id': 'c3', 'ends_on': '2027-01-09'}),
      ]);
      expect(tag, findsNothing);
    });

    test('a failed load leaves the site without campaigns', () async {
      final c = ProviderContainer(
        overrides: fakeBackendOverrides(
          cmsFetch: (_, {publishedOnly = false}) async =>
              throw StateError('offline'),
        ),
      );
      addTearDown(c.dispose);
      expect(await c.read(campaignsProvider.future), isEmpty);
    });

    test('what was closed is remembered in the browser', () {
      var saved = '';
      ProviderContainer open() => ProviderContainer(
        overrides: [
          campaignMemoryProvider.overrideWith(
            () => CampaignMemory(read: () => saved, write: (v) => saved = v),
          ),
        ],
      );
      final first = open();
      first
          .read(campaignMemoryProvider.notifier)
          .close(Campaign.fromRow(offerRow()), CampaignSpot.tag);
      first.dispose();
      final second = open();
      addTearDown(second.dispose);
      expect(second.read(campaignMemoryProvider), {'tag:c1'});
    });

    for (final size in [const Size(360, 640), const Size(1400, 900)]) {
      testWidgets('tag and card fit at ${size.width}, large text too', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpSite(tester, [offerRow()], size: size);
        await tester.tap(tag);
        await tester.pumpAndSettle();
        final r = tester.getRect(card);
        expect(r.left, greaterThanOrEqualTo(0));
        expect(r.top, greaterThanOrEqualTo(0));
        expect(r.right, lessThanOrEqualTo(size.width));
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('home page', () {
    testWidgets('top section, strip and band', (tester) async {
      await pumpSite(tester, [
        offerRow({
          'show_tag': false,
          'show_hero': true,
          'show_strip': true,
          'show_band': true,
        }),
      ], size: const Size(1600, 900));
      expect(
        find.text('We craft living worlds that inspire peace.'),
        findsNothing,
      );
      expect(find.text('New year, new tank.'), findsNWidgets(2));
      expect(find.byKey(const Key('campaign-band')), findsOneWidget);
      expect(find.byKey(const Key('campaign-strip')), findsOneWidget);
      await tester.tap(find.byKey(const Key('campaign-strip-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('campaign-strip')), findsNothing);
      expect(find.byKey(const Key('campaign-band')), findsOneWidget);
    });

    testWidgets('without a campaign nothing changes', (tester) async {
      await pumpSite(tester, [], size: const Size(1600, 900));
      expect(find.textContaining('We craft living worlds'), findsOneWidget);
      expect(find.byKey(const Key('campaign-strip')), findsNothing);
      expect(find.byKey(const Key('campaign-band')), findsNothing);
    });

    testWidgets('the pop-up shows once, then the tag takes over', (
      tester,
    ) async {
      await pumpSite(tester, [
        offerRow({'show_popup': true}),
      ]);
      final popup = find.byKey(const Key('campaign-popup'));
      expect(popup, findsOneWidget);
      expect(tag, findsNothing);
      await tester.tap(find.byKey(const Key('campaign-close')));
      await tester.pumpAndSettle();
      expect(popup, findsNothing);
      expect(tag, findsOneWidget);
    });
  });

  group('campaign page', () {
    for (final size in [const Size(390, 900), const Size(1600, 900)]) {
      testWidgets('offer: choosing a card fills the lead (${size.width})', (
        tester,
      ) async {
        final (_, leads) = await pumpSite(
          tester,
          [offerRow()],
          size: size,
          path: '/offers/new-year',
        );
        expect(find.text('Ends 31 January'), findsOneWidget);
        expect(find.text('From ₹10,200'), findsOneWidget);
        expect(find.text('₹12,000'), findsOneWidget);
        await tapOn(tester, find.byKey(const Key('campaign-option-0')));
        await tester.ensureVisible(find.byKey(const Key('campaign-name')));
        await tester.enterText(find.byKey(const Key('campaign-name')), 'Asha');
        await tester.enterText(
          find.byKey(const Key('campaign-phone')),
          '9876543210',
        );
        await tapOn(tester, find.byKey(const Key('campaign-submit')));
        expect(find.byKey(const Key('campaign-sent')), findsOneWidget);
        expect(leads.single, {
          'name': 'Asha',
          'phone': '9876543210',
          'service_category': 'Custom Aquascape Build',
          'message': 'New year: Desk nano',
          'source': 'campaign',
          'campaign_id': 'c1',
        });
      });

      testWidgets('booking: needs a day, full days stay shut (${size.width})', (
        tester,
      ) async {
        final (_, leads) = await pumpSite(
          tester,
          [bookingRow],
          size: size,
          path: '/offers/summer',
        );
        await tester.ensureVisible(find.byKey(const Key('campaign-name')));
        await tester.enterText(find.byKey(const Key('campaign-name')), 'Asha');
        await tester.enterText(
          find.byKey(const Key('campaign-phone')),
          '9876543210',
        );
        await tapOn(tester, find.byKey(const Key('day-2027-01-13')));
        await tapOn(tester, find.byKey(const Key('campaign-submit')));
        expect(find.text('Please pick a day'), findsOneWidget);
        expect(leads, isEmpty);

        await tapOn(tester, find.byKey(const Key('day-2027-01-14')));
        await tapOn(tester, find.text('Evening 17:00-20:00'));
        expect(find.text('Book Thursday 14 January'), findsOneWidget);
        await tapOn(tester, find.byKey(const Key('campaign-submit')));
        expect(
          leads.single['message'],
          'Summer visits: Thursday 14 January 2027',
        );
        expect(leads.single['preferred_slot'], 'Evening 17:00-20:00');
        expect(leads.single['service_category'], 'Maintenance/AMC');
      });
    }

    testWidgets('an ended or unknown campaign says so', (tester) async {
      await pumpSite(tester, [
        offerRow({'ends_on': '2027-01-09'}),
      ], path: '/offers/new-year');
      expect(find.text('This offer has ended.'), findsOneWidget);
    });
  });

  group('admin', () {
    late List<(String, Map<String, dynamic>)> saved;

    Future<void> pumpEditor(
      WidgetTester tester, {
      String? id,
      List<Map<String, dynamic>> rows = const [],
      Size size = const Size(1200, 3400),
    }) async {
      saved = [];
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final router = GoRouter(
        initialLocation: '/edit',
        routes: [
          GoRoute(
            path: '/edit',
            builder: (_, _) => Scaffold(body: CampaignEditorPage(id: id)),
          ),
          GoRoute(
            path: '/admin/campaigns',
            builder: (_, _) => const Scaffold(body: Text('list')),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            campaignClockProvider.overrideWithValue(() => now),
            mediaUrlProvider.overrideWithValue((p) => 'https://cdn.test/$p'),
            adminCmsRepositoryProvider.overrideWithValue(
              AdminCmsRepository(
                fetchRows: (_) async => rows,
                insertRow: (t, r) async => saved.add((t, r)),
                updateRow: (t, id, r) async {
                  saved.add(('$t/$id', r));
                  return 1;
                },
              ),
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('creates a draft, with an address and place in the list', (
      tester,
    ) async {
      await pumpEditor(
        tester,
        rows: [
          offerRow({'sort_order': 4}),
        ],
      );
      await tapOn(tester, find.byKey(const Key('campaign-save')));
      expect(saved, isEmpty); // name and headline are missing

      await tester.enterText(
        find.byKey(const Key('campaign-name')),
        'New Year',
      );
      await tester.enterText(find.byKey(const Key('campaign-title')), 'Hello.');
      await tester.enterText(
        find.byKey(const Key('campaign-options')),
        'Nano | 30 cm | 100 | 90',
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(CampaignPreview),
          matching: find.text('Hello.'),
        ),
        findsOneWidget,
      );
      await tapOn(tester, find.byKey(const Key('campaign-save')));
      final (table, row) = saved.single;
      expect(table, 'campaigns');
      expect(row['slug'], 'new-year-2');
      expect(row['sort_order'], 5);
      expect(row['is_published'], false);
      expect(row['starts_on'], '2027-01-10');
      expect(find.text('list'), findsOneWidget);
    });

    testWidgets('a booking needs its days', (tester) async {
      await pumpEditor(tester);
      await tester.enterText(find.byKey(const Key('campaign-name')), 'Visits');
      await tester.enterText(find.byKey(const Key('campaign-title')), 'Hello.');
      await tapOn(tester, find.text('Booking'));
      await tapOn(tester, find.byKey(const Key('campaign-save')));
      expect(find.text('Choose the days for visits.'), findsOneWidget);
      expect(saved, isEmpty);
    });

    testWidgets('editing keeps the address; works on a phone', (tester) async {
      await pumpEditor(
        tester,
        id: 'c1',
        rows: [offerRow()],
        size: const Size(390, 900),
      );
      expect(tester.takeException(), isNull);
      await tester.enterText(find.byKey(const Key('campaign-name')), 'Renamed');
      await tester.pumpAndSettle();
      await tapOn(tester, find.byKey(const Key('campaign-save')));
      final (where, row) = saved.single;
      expect(where, 'campaigns/c1');
      expect((row['name'], row['slug']), ('Renamed', 'new-year'));
      expect(row.containsKey('sort_order'), isFalse);
    });
  });
}
