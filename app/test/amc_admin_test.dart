import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/admin/cms/admin_cms_models.dart';
import 'package:goldfish_aquarium/features/admin/cms/admin_cms_repository.dart';
import 'package:goldfish_aquarium/features/admin/cms/amc_admin_page.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

Map<String, dynamic> tier(
  String id,
  String name,
  int order, {
  String? price,
  List<dynamic>? features,
  bool published = true,
}) => {
  'id': id,
  'name': name,
  'price_text': price,
  'features': features ?? [],
  'is_published': published,
  'sort_order': order,
};

class Db {
  List<Map<String, dynamic>> rows = [
    tier(
      'a',
      'Silver',
      0,
      price: '₹1,000/mo',
      features: ['Monthly visit', 'Water test'],
    ),
    tier('b', 'Gold', 1, published: false),
  ];
  bool fail = false;
  int affected = 1;
  int n = 0;

  AdminCmsRepository get repo => AdminCmsRepository(
    fetchRows: (_) async => [...rows]
      ..sort(
        (a, b) => (a['sort_order'] as int).compareTo(b['sort_order'] as int),
      ),
    insertRow: (_, row) async {
      if (fail) throw Exception('x');
      rows = [
        ...rows,
        {...row, 'id': 'n${n++}'},
      ];
    },
    updateRow: (_, id, row) async {
      if (fail) throw Exception('x');
      if (affected > 0) {
        rows = [
          for (final r in rows) r['id'] == id ? {...r, ...row} : r,
        ];
      }
      return affected;
    },
    deleteRow: (_, id) async {
      if (fail) throw Exception('x');
      if (affected > 0) {
        rows = [
          for (final r in rows)
            if (r['id'] != id) r,
        ];
      }
      return affected;
    },
  );
}

Future<void> pump(WidgetTester tester, Db db) async {
  await tester.binding.setSurfaceSize(const Size(1000, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [adminCmsRepositoryProvider.overrideWithValue(db.repo)],
      child: const MaterialApp(home: Scaffold(body: AmcAdminPage())),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> openEdit(WidgetTester tester, String id) async {
  await tester.tap(
    find.descendant(
      of: find.byKey(Key('tier-$id')),
      matching: find.byTooltip('Edit'),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('TierDraft', () {
    test('blank features are dropped and the rest trimmed', () {
      const d = TierDraft(name: 'S', features: [' A ', '', '  ', 'B']);
      expect(d.cleanFeatures, ['A', 'B']);
      expect(d.toRow()['features'], ['A', 'B']);
    });
    test('validation', () {
      expect(const TierDraft().validate(), isNotNull);
      expect(const TierDraft(name: 'S').validate(), isNull);
      expect(TierDraft(name: 'S', priceText: 'x' * 301).validate(), isNotNull);
      expect(TierDraft(name: 'S', features: ['x' * 121]).validate(), isNotNull);
      expect(
        TierDraft(
          name: 'S',
          features: [for (var i = 0; i < 21; i++) 'f$i'],
        ).validate(),
        isNotNull,
      );
    });
    test('price text blank becomes null', () {
      expect(
        const TierDraft(name: 'S', priceText: ' ').toRow()['price_text'],
        isNull,
      );
    });
    test('AdminTier ignores non-string features', () {
      final t = AdminTier.fromJson(
        tier(
          'a',
          'S',
          0,
          features: [
            'ok',
            3,
            null,
            {'x': 1},
          ],
        ),
      );
      expect(t.features, ['ok']);
    });
  });

  testWidgets('lists tiers with price, feature count and hidden marker', (
    tester,
  ) async {
    await pump(tester, Db());
    expect(find.text('Silver'), findsOneWidget);
    expect(find.text('₹1,000/mo · 2 features'), findsOneWidget);
    expect(find.text('0 features · Hidden'), findsOneWidget);
  });

  testWidgets('empty state', (tester) async {
    await pump(tester, Db()..rows = []);
    expect(find.textContaining('No AMC plans yet'), findsOneWidget);
  });

  testWidgets('add a tier with features; blanks are dropped; goes last', (
    tester,
  ) async {
    final db = Db();
    await pump(tester, db);
    await tester.tap(find.byKey(const Key('add-tier')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tier-save')));
    await tester.pumpAndSettle();
    expect(find.text('Enter a tier name'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('tier-name')), ' Platinum ');
    await tester.tap(find.byKey(const Key('add-feature')));
    await tester.tap(find.byKey(const Key('add-feature')));
    await tester.tap(find.byKey(const Key('add-feature')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('feature-0')), 'Weekly visit');
    await tester.enterText(
      find.byKey(const Key('feature-2')),
      ' Priority support ',
    );
    await tester.tap(find.byKey(const Key('tier-save')));
    await tester.pumpAndSettle();
    expect(db.rows.last['name'], 'Platinum');
    expect(db.rows.last['features'], ['Weekly visit', 'Priority support']);
    expect(db.rows.last['sort_order'], 2);
    expect(db.rows.last['price_text'], isNull);
  });

  testWidgets('edit prefills features; remove and reorder them', (
    tester,
  ) async {
    final db = Db();
    await pump(tester, db);
    await openEdit(tester, 'a');
    expect(find.widgetWithText(TextFormField, 'Monthly visit'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Water test'), findsOneWidget);
    await tester.tap(find.byTooltip('Move feature 2 up'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add-feature')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('feature-2')), 'Temp');
    await tester.tap(find.byTooltip('Remove feature 3'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tier-save')));
    await tester.pumpAndSettle();
    expect(db.rows.firstWhere((r) => r['id'] == 'a')['features'], [
      'Water test',
      'Monthly visit',
    ]);
  });

  testWidgets('first feature cannot move up, last cannot move down', (
    tester,
  ) async {
    await pump(tester, Db());
    await openEdit(tester, 'a');
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.arrow_upward).at(0),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.arrow_downward).last,
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets('the visibility switch hides a tier', (tester) async {
    final db = Db();
    await pump(tester, db);
    await openEdit(tester, 'a');
    await tester.tap(find.byKey(const Key('tier-published')));
    await tester.tap(find.byKey(const Key('tier-save')));
    await tester.pumpAndSettle();
    expect(db.rows.firstWhere((r) => r['id'] == 'a')['is_published'], false);
  });

  testWidgets('an over-long feature is refused in the form', (tester) async {
    final db = Db();
    await pump(tester, db);
    await openEdit(tester, 'a');
    await tester.enterText(find.byKey(const Key('feature-0')), 'x' * 121);
    await tester.tap(find.byKey(const Key('tier-save')));
    await tester.pumpAndSettle();
    expect(find.text('At most 120 characters'), findsOneWidget);
    expect(db.rows.firstWhere((r) => r['id'] == 'a')['features'], [
      'Monthly visit',
      'Water test',
    ]);
  });

  testWidgets('prices: one per line, kept when saved and reopened', (
    tester,
  ) async {
    final db = Db()
      ..rows = [tier('a', 'Care', 0, price: '1-2ft: ₹1500 3-4ft: ₹2500')];
    await pump(tester, db);
    expect(
      find.text('1-2ft: ₹1500, 3-4ft: ₹2500 · 0 features'),
      findsOneWidget,
    );
    await openEdit(tester, 'a');
    final field = find.descendant(
      of: find.byKey(const Key('tier-price')),
      matching: find.byType(EditableText),
    );
    String text() => tester.widget<EditableText>(field).controller.text;
    // An older one-line price opens with one pair per line.
    expect(text(), '1-2ft: ₹1500\n3-4ft: ₹2500');
    expect(
      tester.widget<EditableText>(field).textInputAction,
      TextInputAction.newline,
    );
    const typed = '1–2 ft ₹1,500\n3–4 ft ₹2,500\n4–6 ft ₹3,500';
    await tester.enterText(find.byKey(const Key('tier-price')), typed);
    await tester.tap(find.byKey(const Key('tier-save')));
    await tester.pumpAndSettle();
    expect(db.rows.single['price_text'], typed);
    await openEdit(tester, 'a');
    expect(text(), typed);
  });

  testWidgets('move and delete', (tester) async {
    final db = Db();
    await pump(tester, db);
    await dragRow(tester, find.byKey(const Key('tier-a')), 110);
    expect(db.rows.firstWhere((r) => r['id'] == 'a')['sort_order'], 1);
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('tier-a')),
        matching: find.byTooltip('Delete'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(db.rows.length, 2);
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('tier-a')),
        matching: find.byTooltip('Delete'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-confirm')));
    await tester.pumpAndSettle();
    expect(db.rows.length, 1);
  });

  testWidgets('a failed save is reported', (tester) async {
    final db = Db()..fail = true;
    await pump(tester, db);
    await openEdit(tester, 'a');
    await tester.tap(find.byKey(const Key('tier-save')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not save'), findsOneWidget);
  });

  testWidgets('a tier removed meanwhile is reported', (tester) async {
    final db = Db()..affected = 0;
    await pump(tester, db);
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('tier-a')),
        matching: find.byTooltip('Delete'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-confirm')));
    await tester.pumpAndSettle();
    expect(find.textContaining('no longer exists'), findsOneWidget);
  });
}
