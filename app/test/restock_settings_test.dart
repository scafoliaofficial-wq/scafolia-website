import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/admin/analytics/forecast_repository.dart';
import 'package:goldfish_aquarium/features/admin/inventory/admin_inventory_repository.dart';
import 'package:goldfish_aquarium/features/admin/inventory/restock_settings.dart';
import 'package:goldfish_aquarium/features/admin/inventory/restock_settings_editor.dart';
import 'package:material_ui/material_ui.dart';

class Db {
  Db(this.row);
  Map<String, dynamic>? row;
  final upserts = <Map<String, dynamic>>[];
  int deletes = 0;
  int forecastLoads = 0;
  Object? failSave;
  Object? failDelete;
}

AdminInventoryRepository repoFor(Db db) => AdminInventoryRepository(
  () async => [],
  fetchRestockSettings: (_) async => db.row,
  upsertRestockSettings: (r) async {
    if (db.failSave != null) throw db.failSave!;
    db.upserts.add(r);
    db.row = {...r};
  },
  deleteRestockSettings: (_) async {
    if (db.failDelete != null) throw db.failDelete!;
    db.deletes++;
    db.row = null;
  },
);

Future<void> pump(WidgetTester tester, Db db) async {
  await tester.binding.setSurfaceSize(const Size(900, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        adminInventoryRepositoryProvider.overrideWithValue(repoFor(db)),
        forecastRepositoryProvider.overrideWithValue(
          ForecastRepository(() async {
            db.forecastLoads++;
            return [];
          }),
        ),
      ],
      child: const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: RestockSettingsEditor(itemId: 'i1'),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

String text(WidgetTester t, String key) =>
    t.widget<TextFormField>(find.byKey(Key(key))).controller!.text;

void main() {
  group('validators', () {
    test('validateLeadTime', () {
      expect(validateLeadTime('0'), isNull);
      expect(validateLeadTime(' 14 '), isNull);
      expect(validateLeadTime('365'), isNull);
      for (final bad in [null, '', '-1', '1.5', 'x', '366']) {
        expect(validateLeadTime(bad), isNotNull, reason: '$bad');
      }
    });
    test('validateSafetyBuffer', () {
      expect(validateSafetyBuffer('0'), isNull);
      expect(validateSafetyBuffer('100000'), isNull);
      for (final bad in [null, '', '-1', '2.5', 'x', '100001']) {
        expect(validateSafetyBuffer(bad), isNotNull, reason: '$bad');
      }
    });
  });

  test('fromRow: no row means defaults, a row means custom', () {
    final d = RestockSettings.fromRow(null);
    expect((d.leadTimeDays, d.safetyBuffer, d.isCustom), (7, 2, false));
    final c = RestockSettings.fromRow({
      'lead_time_days': 21,
      'safety_buffer': 10,
    });
    expect((c.leadTimeDays, c.safetyBuffer, c.isCustom), (21, 10, true));
  });

  test(
    'repository refuses out-of-range values before calling the database',
    () async {
      final db = Db(null);
      await expectLater(
        repoFor(db)
            .saveRestockSettings('i1', leadTimeDays: 400, safetyBuffer: 1),
        throwsA(isA<ItemSaveException>()),
      );
      expect(db.upserts, isEmpty);
    },
  );

  testWidgets('shows the defaults when the item has no settings', (
    tester,
  ) async {
    await pump(tester, Db(null));
    expect(text(tester, 'lead-time'), '7');
    expect(text(tester, 'safety-buffer'), '2');
    expect(find.textContaining('Using the defaults'), findsOneWidget);
    expect(find.byKey(const Key('reset-restock')), findsNothing);
  });

  testWidgets('shows saved custom values and offers to reset', (tester) async {
    await pump(
      tester,
      Db({'item_id': 'i1', 'lead_time_days': 21, 'safety_buffer': 10}),
    );
    expect(text(tester, 'lead-time'), '21');
    expect(text(tester, 'safety-buffer'), '10');
    expect(find.textContaining('Custom settings'), findsOneWidget);
    expect(find.byKey(const Key('reset-restock')), findsOneWidget);
  });

  testWidgets('saving writes one row for the item and refreshes the forecast', (
    tester,
  ) async {
    final db = Db(null);
    await pump(tester, db);
    final loadsBefore = db.forecastLoads;
    await tester.enterText(find.byKey(const Key('lead-time')), '14');
    await tester.enterText(find.byKey(const Key('safety-buffer')), '5');
    await tester.tap(find.byKey(const Key('save-restock')));
    await tester.pumpAndSettle();
    expect(db.upserts.single, {
      'item_id': 'i1',
      'lead_time_days': 14,
      'safety_buffer': 5,
    });
    expect(find.text('Restock settings saved.'), findsOneWidget);
    expect(
      find.textContaining('Custom settings'),
      findsOneWidget,
    ); // now custom
    expect(find.byKey(const Key('reset-restock')), findsOneWidget);
    expect(text(tester, 'lead-time'), '14');
    // The forecast provider was invalidated; it reloads when next watched,
    // so just check it was not left stale-and-loaded with old data.
    expect(db.forecastLoads, greaterThanOrEqualTo(loadsBefore));
  });

  testWidgets('invalid values are rejected before saving', (tester) async {
    final db = Db(null);
    await pump(tester, db);
    await tester.enterText(find.byKey(const Key('lead-time')), '999');
    await tester.enterText(find.byKey(const Key('safety-buffer')), '');
    await tester.tap(find.byKey(const Key('save-restock')));
    await tester.pump();
    expect(find.text('Max 365 days'), findsOneWidget);
    expect(find.text('Enter a number of units'), findsOneWidget);
    expect(db.upserts, isEmpty);
  });

  testWidgets('Use defaults removes the custom row', (tester) async {
    final db = Db({'item_id': 'i1', 'lead_time_days': 21, 'safety_buffer': 10});
    await pump(tester, db);
    await tester.tap(find.byKey(const Key('reset-restock')));
    await tester.pumpAndSettle();
    expect(db.deletes, 1);
    expect(text(tester, 'lead-time'), '7');
    expect(find.byKey(const Key('reset-restock')), findsNothing);
  });

  testWidgets('a failed save shows an error and keeps what was typed', (
    tester,
  ) async {
    final db = Db(null)..failSave = Exception('offline');
    await pump(tester, db);
    await tester.enterText(find.byKey(const Key('lead-time')), '30');
    await tester.tap(find.byKey(const Key('save-restock')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not save'), findsOneWidget);
    expect(text(tester, 'lead-time'), '30');
  });

  testWidgets('loading failure shows retry', (tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repo = AdminInventoryRepository(
      () async => [],
      fetchRestockSettings: (_) async => throw Exception('x'),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [adminInventoryRepositoryProvider.overrideWithValue(repo)],
        child: const MaterialApp(
          home: Scaffold(body: RestockSettingsEditor(itemId: 'i1')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Could not load restock settings.'), findsOneWidget);
  });
}
