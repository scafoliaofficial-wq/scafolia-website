import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:goldfish_aquarium/features/admin/inventory/admin_inventory_repository.dart';
import 'package:goldfish_aquarium/features/admin/inventory/inventory_page.dart';
import 'package:goldfish_aquarium/features/admin/inventory/item_form_page.dart';
import 'package:material_ui/material_ui.dart';

class Saved {
  Map<String, dynamic>? row;
  String? id;
  int calls = 0;
}

final categories = [
  {'id': 'c1', 'name': 'Goldfish', 'kind': 'livestock'},
  {'id': 'c2', 'name': 'Food', 'kind': 'dry_goods'},
];

final existing = {
  'id': 'i1',
  'name': 'Oranda',
  'slug': 'oranda',
  'kind': 'livestock',
  'category_id': 'c1',
  'base_price': 250,
  'price_on_request': false,
  'stock_quantity': 9,
  'low_stock_threshold': 2,
  'is_published': false,
  'badges': ['Captive-Bred'],
};

Future<GoRouter> pump(
  WidgetTester tester,
  Saved saved, {
  String start = '/admin/inventory/new',
  Object? saveError,
}) async {
  await tester.binding.setSurfaceSize(const Size(1000, 1800));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final repo = AdminInventoryRepository(
    () async => [],
    fetchOne: (id) async => id == 'i1' ? existing : null,
    fetchCategories: () async => categories,
    fetchVariants: (_) async => [],
    fetchRestockSettings: (_) async => null,
    save: (row, id) async {
      saved.calls++;
      if (saveError != null) throw saveError;
      saved.row = row;
      saved.id = id;
      return id ?? 'new-id';
    },
  );
  final router = GoRouter(
    initialLocation: start,
    routes: [
      GoRoute(
        path: '/admin/inventory',
        builder: (c, s) => const Scaffold(body: Text('list')),
        routes: [
          GoRoute(
            path: 'new',
            builder: (c, s) => const Scaffold(body: ItemFormPage()),
          ),
          GoRoute(
            path: ':id',
            builder: (c, s) =>
                Scaffold(body: ItemFormPage(itemId: s.pathParameters['id'])),
          ),
        ],
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [adminInventoryRepositoryProvider.overrideWithValue(repo)],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

Finder field(String label) => find.widgetWithText(TextFormField, label);

void main() {
  testWidgets('new item: URL name follows the name until edited by hand', (
    tester,
  ) async {
    await pump(tester, Saved());
    await tester.enterText(field('Name'), 'Red Oranda');
    await tester.pump();
    expect(
      tester.widget<TextFormField>(field('URL name')).controller!.text,
      'red-oranda',
    );
    await tester.enterText(field('URL name'), 'custom');
    await tester.enterText(field('Name'), 'Red Oranda Jumbo');
    await tester.pump();
    expect(
      tester.widget<TextFormField>(field('URL name')).controller!.text,
      'custom',
    );
  });

  testWidgets('empty required fields block saving', (tester) async {
    final s = Saved();
    await pump(tester, s);
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pump();
    expect(find.text('Enter a name'), findsOneWidget);
    expect(find.text('Enter a URL name'), findsOneWidget);
    expect(s.calls, 0);
  });

  testWidgets(
    'saves a new item with stock, badges and publish flag, then returns to the list',
    (tester) async {
      final s = Saved();
      await pump(tester, s);
      await tester.enterText(field('Name'), 'Red Oranda');
      await tester.enterText(field('Price (₹)'), '250');
      await tester.enterText(field('Starting stock'), '12');
      await tester.tap(find.widgetWithText(FilterChip, 'Captive-Bred'));
      await tester.enterText(find.byKey(const Key('custom-badge')), 'Rare');
      await tester.tap(find.byTooltip('Add badge'));
      await tester.pump();
      await tester.tap(find.byKey(const Key('publish-switch')));
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();

      expect(s.id, isNull);
      expect(s.row!['name'], 'Red Oranda');
      expect(s.row!['slug'], 'red-oranda');
      expect(s.row!['base_price'], 250);
      expect(s.row!['stock_quantity'], 12);
      expect(s.row!['is_published'], isTrue);
      expect(s.row!['badges'], ['Captive-Bred', 'Rare']);
      expect(find.text('list'), findsOneWidget);
    },
  );

  testWidgets(
    'price on request disables the price field and clears the price',
    (tester) async {
      final s = Saved();
      await pump(tester, s);
      await tester.enterText(field('Name'), 'Rare Fish');
      await tester.enterText(field('Price (₹)'), '999');
      await tester.tap(find.byKey(const Key('por-switch')));
      await tester.pump();
      expect(tester.widget<TextFormField>(field('Price (₹)')).enabled, isFalse);
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(s.row!['base_price'], isNull);
      expect(s.row!['price_on_request'], isTrue);
    },
  );

  testWidgets('switching type clears a category of the other type', (
    tester,
  ) async {
    final s = Saved();
    await pump(tester, s);
    await tester.enterText(field('Name'), 'Flakes');
    await tester.tap(find.byType(DropdownButtonFormField<String?>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Goldfish').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dry goods').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(s.row!['kind'], 'dry_goods');
    expect(s.row!['category_id'], isNull);
  });

  testWidgets('edit: loads the item, stock is read-only and not saved', (
    tester,
  ) async {
    final s = Saved();
    await pump(tester, s, start: '/admin/inventory/i1');
    expect(
      tester.widget<TextFormField>(field('Name')).controller!.text,
      'Oranda',
    );
    expect(
      tester
          .widget<TextField>(
            find.descendant(
              of: field('Stock'),
              matching: find.byType(TextField),
            ),
          )
          .readOnly,
      isTrue,
    );
    await tester.enterText(field('Name'), 'Oranda Special');
    await tester.pump();
    // An existing item's URL name does not change when the name does.
    expect(
      tester.widget<TextFormField>(field('URL name')).controller!.text,
      'oranda',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(s.id, 'i1');
    expect(s.row!['name'], 'Oranda Special');
    expect(s.row!.containsKey('stock_quantity'), isFalse);
  });

  testWidgets('edit: unknown id shows a not-found message', (tester) async {
    await pump(tester, Saved(), start: '/admin/inventory/nope');
    expect(find.text('This item no longer exists.'), findsOneWidget);
  });

  testWidgets(
    'a duplicate URL name shows a clear message and stays on the form',
    (tester) async {
      final s = Saved();
      await pump(
        tester,
        s,
        saveError: Exception(
          'duplicate key value violates unique constraint 23505',
        ),
      );
      await tester.enterText(field('Name'), 'Red Oranda');
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(find.textContaining('already uses that URL name'), findsOneWidget);
      expect(find.text('list'), findsNothing);
    },
  );

  testWidgets('list: Add item and row tap open the form', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repo = AdminInventoryRepository(
      () async => [
        {
          'id': 'i1',
          'name': 'Oranda',
          'slug': 'oranda',
          'kind': 'livestock',
          'stock_quantity': 1,
          'low_stock_threshold': 3,
          'is_published': true,
          'price_on_request': false,
          'base_price': 10,
        },
      ],
    );
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (c, s) => const Scaffold(body: InventoryPage()),
        ),
        GoRoute(
          path: '/admin/inventory/new',
          builder: (c, s) => const Text('new form'),
        ),
        GoRoute(
          path: '/admin/inventory/:id',
          builder: (c, s) => Text('edit ${s.pathParameters['id']}'),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [adminInventoryRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Oranda'));
    await tester.pumpAndSettle();
    expect(find.text('edit i1'), findsOneWidget);
    router.go('/');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add-item')));
    await tester.pumpAndSettle();
    expect(find.text('new form'), findsOneWidget);
  });
}
