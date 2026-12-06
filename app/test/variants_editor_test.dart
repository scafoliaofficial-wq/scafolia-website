import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/admin/inventory/admin_inventory_repository.dart';
import 'package:goldfish_aquarium/features/admin/inventory/variant_draft.dart';
import 'package:goldfish_aquarium/features/admin/inventory/variants_editor.dart';
import 'package:material_ui/material_ui.dart';

class Applied {
  List<String> removed = [];
  List<Map<String, dynamic>> existing = [];
  List<Map<String, dynamic>> added = [];
  int calls = 0;
}

Map<String, dynamic> vrow(
  String id,
  String label, {
  num? price = 100,
  int stock = 3,
}) => {
  'id': id,
  'item_id': 'i1',
  'label': label,
  'size_class': null,
  'price': price,
  'price_on_request': false,
  'stock_quantity': stock,
  'sort_order': 0,
  'is_published': true,
};

Future<Applied> pump(
  WidgetTester tester,
  List<Map<String, dynamic>> rows, {
  Object? failWith,
}) async {
  final a = Applied();
  await tester.binding.setSurfaceSize(const Size(1000, 2400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final repo = AdminInventoryRepository(
    () async => [],
    fetchVariants: (_) async => rows,
    applyVariants:
        ({required removedIds, required existing, required added}) async {
          a.calls++;
          if (failWith != null) throw failWith;
          a.removed = removedIds;
          a.existing = existing;
          a.added = added;
        },
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [adminInventoryRepositoryProvider.overrideWithValue(repo)],
      child: const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: VariantsEditor(itemId: 'i1')),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return a;
}

String labelAt(WidgetTester t, int i) => t
    .widget<TextFormField>(find.byKey(Key('variant-label-$i')))
    .controller!
    .text;

Future<void> save(WidgetTester t) async {
  await t.tap(find.byKey(const Key('save-variants')));
  await t.pumpAndSettle();
}

void main() {
  group('VariantDraft / helpers', () {
    test(
      'toRow: stock only for new variants, price cleared by price on request',
      () {
        const fresh = VariantDraft(
          label: ' Pair ',
          price: 50,
          priceOnRequest: true,
          stockQuantity: 4,
        );
        final r = fresh.toRow('i1', 2);
        expect(r.containsKey('id'), isFalse);
        expect(r['label'], 'Pair');
        expect(r['price'], isNull);
        expect(r['sort_order'], 2);
        expect(r['stock_quantity'], 4);

        const old = VariantDraft(
          id: 'v1',
          label: 'A',
          price: 50,
          stockQuantity: 9,
        );
        final o = old.toRow('i1', 0);
        expect(o['id'], 'v1');
        expect(o.containsKey('stock_quantity'), isFalse);
        expect(o['price'], 50);
      },
    );

    test('duplicate labels are found ignoring case and spaces', () {
      expect(firstDuplicateLabel(['2 in', '3 in']), isNull);
      expect(firstDuplicateLabel(['2 in', ' 2 IN ']), '2 IN');
      expect(firstDuplicateLabel(['', '']), isNull);
    });

    test('validateVariantLabel', () {
      expect(validateVariantLabel('Pair'), isNull);
      expect(validateVariantLabel(' '), isNotNull);
      expect(validateVariantLabel('a' * 61), isNotNull);
    });
  });

  group('repository.saveVariants', () {
    test('splits new and existing rows and numbers them by position', () async {
      final a = Applied();
      final repo = AdminInventoryRepository(
        () async => [],
        applyVariants:
            ({required removedIds, required existing, required added}) async {
              a.removed = removedIds;
              a.existing = existing;
              a.added = added;
            },
      );
      await repo.saveVariants(
        'i1',
        const [
          VariantDraft(id: 'v1', label: 'A'),
          VariantDraft(label: 'B'),
          VariantDraft(id: 'v3', label: 'C'),
        ],
        removedIds: ['gone'],
      );
      expect(a.removed, ['gone']);
      expect(a.existing.map((r) => (r['id'], r['sort_order'])), [
        ('v1', 0),
        ('v3', 2),
      ]);
      expect(a.added.single['label'], 'B');
      expect(a.added.single['sort_order'], 1);
    });

    test('duplicate labels are refused before anything is sent', () async {
      var calls = 0;
      final repo = AdminInventoryRepository(
        () async => [],
        applyVariants: ({
          required removedIds,
          required existing,
          required added,
        }) async => calls++,
      );
      await expectLater(
        repo.saveVariants('i1', const [
          VariantDraft(label: 'A'),
          VariantDraft(label: 'a'),
        ]),
        throwsA(isA<ItemSaveException>()),
      );
      expect(calls, 0);
    });
  });

  testWidgets(
    'shows existing variants and an empty message when there are none',
    (tester) async {
      await pump(tester, [vrow('v1', '2 in'), vrow('v2', '3.5 in')]);
      expect(labelAt(tester, 0), '2 in');
      expect(labelAt(tester, 1), '3.5 in');
      await pump(tester, []);
      expect(find.textContaining('No variants'), findsOneWidget);
    },
  );

  testWidgets('Save is disabled until something changes', (tester) async {
    await pump(tester, [vrow('v1', '2 in')]);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('save-variants')))
          .onPressed,
      isNull,
    );
    await tester.enterText(find.byKey(const Key('variant-label-0')), '2.5 in');
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('save-variants')))
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('add a variant and save: sent as new with starting stock', (
    tester,
  ) async {
    final a = await pump(tester, [vrow('v1', '2 in')]);
    await tester.tap(find.byKey(const Key('add-variant')));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('variant-label-1')), 'Pair');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Starting stock'),
      '6',
    );
    await save(tester);
    expect(a.calls, 1);
    expect(a.added.single['label'], 'Pair');
    expect(a.added.single['stock_quantity'], 6);
    expect(a.existing.single['id'], 'v1');
    expect(a.existing.single.containsKey('stock_quantity'), isFalse);
  });

  testWidgets(
    'remove sends the id of a saved variant; removing a new one sends nothing',
    (tester) async {
      final a = await pump(tester, [vrow('v1', '2 in'), vrow('v2', '3 in')]);
      await tester.tap(find.byTooltip('Remove variant').first);
      await tester.pump();
      await tester.tap(find.byKey(const Key('add-variant')));
      await tester.pump();
      await tester.tap(
        find.byTooltip('Remove variant').last,
      ); // the unsaved one
      await tester.pump();
      await save(tester);
      expect(a.removed, ['v1']);
      expect(a.added, isEmpty);
      expect(a.existing.single['id'], 'v2');
      expect(a.existing.single['sort_order'], 0);
    },
  );

  testWidgets('move up / down changes the saved order', (tester) async {
    final a = await pump(tester, [
      vrow('v1', 'A'),
      vrow('v2', 'B'),
      vrow('v3', 'C'),
    ]);
    await tester.tap(find.byTooltip('Move down').first); // A below B
    await tester.pump();
    expect(
      [labelAt(tester, 0), labelAt(tester, 1), labelAt(tester, 2)],
      ['B', 'A', 'C'],
    );
    await tester.tap(find.byTooltip('Move up').last); // C above A
    await tester.pump();
    expect(
      [labelAt(tester, 0), labelAt(tester, 1), labelAt(tester, 2)],
      ['B', 'C', 'A'],
    );
    await save(tester);
    expect(a.existing.map((r) => (r['id'], r['sort_order'])), [
      ('v2', 0),
      ('v3', 1),
      ('v1', 2),
    ]);
  });

  testWidgets('first row cannot move up, last cannot move down', (
    tester,
  ) async {
    await pump(tester, [vrow('v1', 'A'), vrow('v2', 'B')]);
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.arrow_upward).first,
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

  testWidgets('empty label blocks saving', (tester) async {
    final a = await pump(tester, [vrow('v1', 'A')]);
    await tester.enterText(find.byKey(const Key('variant-label-0')), '');
    await tester.pump();
    await save(tester);
    expect(find.text('Enter a label'), findsOneWidget);
    expect(a.calls, 0);
  });

  testWidgets('duplicate labels show a clear message', (tester) async {
    final a = await pump(tester, [vrow('v1', 'A'), vrow('v2', 'B')]);
    await tester.enterText(find.byKey(const Key('variant-label-1')), 'a');
    await tester.pump();
    await save(tester);
    expect(find.textContaining('Two variants are called'), findsOneWidget);
    expect(a.calls, 0);
  });

  testWidgets(
    'existing stock is read-only; price on request disables the price',
    (tester) async {
      await pump(tester, [vrow('v1', 'A', stock: 7)]);
      final stock = tester.widget<TextField>(
        find.descendant(
          of: find.widgetWithText(TextFormField, 'Stock'),
          matching: find.byType(TextField),
        ),
      );
      expect(stock.readOnly, isTrue);
      await tester.tap(find.byKey(const Key('variant-por-0')));
      await tester.pump();
      final price = tester.widget<TextFormField>(
        find.widgetWithText(TextFormField, 'Price (₹)'),
      );
      expect(price.enabled, isFalse);
    },
  );

  testWidgets('a failed save shows an error and keeps the edits', (
    tester,
  ) async {
    await pump(tester, [vrow('v1', 'A')], failWith: Exception('offline'));
    await tester.enterText(find.byKey(const Key('variant-label-0')), 'A2');
    await tester.pump();
    await save(tester);
    expect(find.textContaining('Could not save variants'), findsOneWidget);
    expect(labelAt(tester, 0), 'A2');
  });
}
