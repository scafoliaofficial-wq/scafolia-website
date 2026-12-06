import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:goldfish_aquarium/features/admin/inventory/admin_category.dart';
import 'package:goldfish_aquarium/features/admin/inventory/admin_inventory_repository.dart';
import 'package:goldfish_aquarium/features/admin/inventory/categories_page.dart';
import 'package:goldfish_aquarium/features/admin/inventory/inventory_page.dart';
import 'package:material_ui/material_ui.dart';

Map<String, dynamic> row(
  String id,
  String name, {
  String kind = 'livestock',
  int order = 0,
  int items = 0,
}) => {
  'id': id,
  'name': name,
  'slug': name.toLowerCase(),
  'kind': kind,
  'sort_order': order,
  'catalog_items': [
    {'count': items},
  ],
};

class Db {
  Db(this.rows);
  List<Map<String, dynamic>> rows;
  final saved = <(Map<String, dynamic>, String?)>[];
  final deleted = <String>[];
  Object? failSave;
  Object? failDelete;
}

Future<Db> pump(WidgetTester tester, List<Map<String, dynamic>> rows) async {
  final db = Db(rows);
  await tester.binding.setSurfaceSize(const Size(1200, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final repo = AdminInventoryRepository(
    () async => [],
    fetchCategoryRows: () async => db.rows,
    saveCategoryRow: (r, id) async {
      if (db.failSave != null) throw db.failSave!;
      db.saved.add((r, id));
    },
    deleteCategoryRow: (id) async {
      if (db.failDelete != null) throw db.failDelete!;
      db.deleted.add(id);
      db.rows = [
        for (final r in db.rows)
          if (r['id'] != id) r,
      ];
    },
    fetchCategories: () async => [],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [adminInventoryRepositoryProvider.overrideWithValue(repo)],
      child: const MaterialApp(home: Scaffold(body: CategoriesPage())),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}

Finder field(String label) => find.widgetWithText(TextFormField, label);

void main() {
  group('AdminCategory.fromJson', () {
    test('reads the embedded item count', () {
      expect(
        AdminCategory.fromJson(row('1', 'Goldfish', items: 4)).itemCount,
        4,
      );
    });
    test('missing or odd count is 0', () {
      final j = row('1', 'X')..['catalog_items'] = [];
      expect(AdminCategory.fromJson(j).itemCount, 0);
      expect(
        AdminCategory.fromJson(row('1', 'X')..remove('catalog_items'))
            .itemCount,
        0,
      );
    });
  });

  testWidgets('lists categories with type, order and item count', (
    tester,
  ) async {
    await pump(tester, [
      row('1', 'Goldfish', order: 1, items: 3),
      row('2', 'Food', kind: 'dry_goods', order: 2),
    ]);
    expect(find.text('Goldfish'), findsOneWidget);
    expect(find.text('Dry goods'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('empty state', (tester) async {
    await pump(tester, []);
    expect(find.text('No categories yet.'), findsOneWidget);
  });

  testWidgets('add: URL name follows the name, saves a new category', (
    tester,
  ) async {
    final db = await pump(tester, []);
    await tester.tap(find.byKey(const Key('add-category')));
    await tester.pumpAndSettle();
    await tester.enterText(field('Name'), 'Tank Decor');
    await tester.pump();
    expect(
      tester.widget<TextFormField>(field('URL name')).controller!.text,
      'tank-decor',
    );
    await tester.enterText(field('Order'), '5');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    final (saved, id) = db.saved.single;
    expect(id, isNull);
    expect(saved['name'], 'Tank Decor');
    expect(saved['slug'], 'tank-decor');
    expect(saved['sort_order'], 5);
    expect(saved['kind'], 'livestock');
  });

  testWidgets('dialog validates before saving', (tester) async {
    final db = await pump(tester, []);
    await tester.tap(find.byKey(const Key('add-category')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pump();
    expect(find.text('Enter a name'), findsOneWidget);
    expect(db.saved, isEmpty);
  });

  testWidgets('edit: keeps the URL name when renaming, sends the id', (
    tester,
  ) async {
    final db = await pump(tester, [row('1', 'Goldfish')]);
    await tester.tap(find.byKey(const Key('edit-1')));
    await tester.pumpAndSettle();
    await tester.enterText(field('Name'), 'Fancy Goldfish');
    await tester.pump();
    expect(
      tester.widget<TextFormField>(field('URL name')).controller!.text,
      'goldfish',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(db.saved.single.$2, '1');
    expect(db.saved.single.$1['name'], 'Fancy Goldfish');
  });

  testWidgets('tapping a row also opens the editor', (tester) async {
    await pump(tester, [row('1', 'Goldfish')]);
    await tester.tap(find.text('Goldfish'));
    await tester.pumpAndSettle();
    expect(find.text('Edit category'), findsOneWidget);
  });

  testWidgets('type is locked while items use the category', (tester) async {
    await pump(tester, [row('1', 'Goldfish', items: 2)]);
    await tester.tap(find.byKey(const Key('edit-1')));
    await tester.pumpAndSettle();
    expect(find.text('Locked while items use this category'), findsOneWidget);
    expect(
      tester
          .widget<DropdownButtonFormField<String>>(
            find.byType(DropdownButtonFormField<String>),
          )
          .onChanged,
      isNull,
    );
  });

  testWidgets('duplicate URL name shows a clear message', (tester) async {
    final db = await pump(tester, []);
    db.failSave = Exception(
      'duplicate key value violates unique constraint 23505',
    );
    await tester.tap(find.byKey(const Key('add-category')));
    await tester.pumpAndSettle();
    await tester.enterText(field('Name'), 'Goldfish');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(find.textContaining('already uses that URL name'), findsOneWidget);
  });

  testWidgets(
    'delete warns about items; confirming deletes, cancelling does not',
    (tester) async {
      final db = await pump(tester, [row('1', 'Goldfish', items: 2)]);
      await tester.tap(find.byKey(const Key('delete-1')));
      await tester.pumpAndSettle();
      expect(find.textContaining('2 items will be kept'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(db.deleted, isEmpty);

      await tester.tap(find.byKey(const Key('delete-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(db.deleted, ['1']);
      expect(find.text('No categories yet.'), findsOneWidget);
    },
  );

  testWidgets('failed delete shows an error and keeps the row', (tester) async {
    final db = await pump(tester, [row('1', 'Goldfish')]);
    db.failDelete = Exception('offline');
    await tester.tap(find.byKey(const Key('delete-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Could not delete the category'),
      findsOneWidget,
    );
    expect(find.text('Goldfish'), findsOneWidget);
  });

  testWidgets(
    'inventory page links here, and the categories route is not read as an item id',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repo = AdminInventoryRepository(
        () async => [],
        fetchCategoryRows: () async => [],
      );
      final router = GoRouter(
        initialLocation: '/admin/inventory',
        routes: [
          GoRoute(
            path: '/admin/inventory',
            builder: (c, s) => const Scaffold(body: InventoryPage()),
            routes: [
              GoRoute(
                path: 'categories',
                builder: (c, s) => const Scaffold(body: CategoriesPage()),
              ),
              GoRoute(path: ':id', builder: (c, s) => const Text('item form')),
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
      await tester.tap(find.byKey(const Key('manage-categories')));
      await tester.pumpAndSettle();
      expect(find.byType(CategoriesPage), findsOneWidget);
      expect(find.text('item form'), findsNothing);
    },
  );
}
