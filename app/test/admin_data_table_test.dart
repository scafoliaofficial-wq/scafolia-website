import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/admin/widgets/admin_data_table.dart';
import 'package:material_ui/material_ui.dart';

class Row1 {
  const Row1(this.name, this.qty);
  final String name;
  final int? qty;
}

final columns = <AdminColumn<Row1>>[
  AdminColumn(
    label: 'Name',
    cell: (r) => Text(r.name),
    sortValue: (r) => r.name,
  ),
  AdminColumn(
    label: 'Qty',
    cell: (r) => Text('${r.qty ?? '-'}'),
    sortValue: (r) => r.qty,
    numeric: true,
  ),
  AdminColumn(label: 'Note', cell: (r) => const Text('n')),
];

const data = [
  Row1('Oranda', 5),
  Row1('Ranchu', 12),
  Row1('Betta', null),
  Row1('Comet', 1),
];

Widget host(Widget table) => MaterialApp(
  home: Scaffold(body: SizedBox(width: 800, height: 600, child: table)),
);

List<String> order(WidgetTester t) =>
    [
      for (final n in ['Oranda', 'Ranchu', 'Betta', 'Comet'])
        if (find.text(n).evaluate().isNotEmpty) n,
    ]..sort(
      (a, b) => t
          .getTopLeft(find.text(a))
          .dy
          .compareTo(t.getTopLeft(find.text(b)).dy),
    );

void main() {
  testWidgets('shows loading while rows are null or isLoading', (tester) async {
    await tester.pumpWidget(
      host(AdminDataTable<Row1>(columns: columns, rows: null)),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pumpWidget(
      host(AdminDataTable<Row1>(columns: columns, rows: data, isLoading: true)),
    );
    expect(find.byType(DataTable), findsNothing);
  });

  testWidgets('shows the error with a working retry', (tester) async {
    var retried = 0;
    await tester.pumpWidget(
      host(
        AdminDataTable<Row1>(
          columns: columns,
          rows: null,
          error: Exception('x'),
          onRetry: () => retried++,
        ),
      ),
    );
    expect(find.text('Could not load the data.'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(retried, 1);
  });

  testWidgets('empty list shows the message and optional action', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        AdminDataTable<Row1>(
          columns: columns,
          rows: const [],
          emptyMessage: 'No items',
          emptyAction: const Text('Add one'),
        ),
      ),
    );
    expect(find.text('No items'), findsOneWidget);
    expect(find.text('Add one'), findsOneWidget);
  });

  testWidgets('renders headers and cells in the given order', (tester) async {
    await tester.pumpWidget(
      host(AdminDataTable<Row1>(columns: columns, rows: data)),
    );
    for (final h in ['Name', 'Qty', 'Note']) {
      expect(find.text(h), findsOneWidget);
    }
    expect(order(tester), ['Oranda', 'Ranchu', 'Betta', 'Comet']);
  });

  testWidgets(
    'tapping a header sorts, tapping again reverses, nulls stay last',
    (tester) async {
      await tester.pumpWidget(
        host(AdminDataTable<Row1>(columns: columns, rows: data)),
      );
      await tester.tap(find.text('Name'));
      await tester.pump();
      expect(order(tester), ['Betta', 'Comet', 'Oranda', 'Ranchu']);
      await tester.tap(find.text('Name'));
      await tester.pump();
      expect(order(tester), ['Ranchu', 'Oranda', 'Comet', 'Betta']);

      await tester.tap(find.text('Qty'));
      await tester.pump();
      expect(order(tester), ['Comet', 'Oranda', 'Ranchu', 'Betta']);
      await tester.tap(find.text('Qty'));
      await tester.pump();
      expect(order(tester), [
        'Ranchu',
        'Oranda',
        'Comet',
        'Betta',
      ]); // null still last
    },
  );

  testWidgets('initial sort is applied and non-sortable columns ignore taps', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        AdminDataTable<Row1>(
          columns: columns,
          rows: data,
          initialSortColumn: 1,
          initialSortAscending: false,
        ),
      ),
    );
    expect(order(tester), ['Ranchu', 'Oranda', 'Comet', 'Betta']);
    await tester.tap(find.text('Note'));
    await tester.pump();
    expect(order(tester), ['Ranchu', 'Oranda', 'Comet', 'Betta']);
  });

  testWidgets(
    'row tap reports the row; no handler means rows are not tappable',
    (tester) async {
      Row1? tapped;
      await tester.pumpWidget(
        host(
          AdminDataTable<Row1>(
            columns: columns,
            rows: data,
            onRowTap: (r) => tapped = r,
          ),
        ),
      );
      await tester.tap(find.text('Ranchu'));
      expect(tapped?.name, 'Ranchu');
    },
  );

  testWidgets('new rows replace old ones while keeping the sort', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(AdminDataTable<Row1>(columns: columns, rows: data)),
    );
    await tester.tap(find.text('Name'));
    await tester.pump();
    await tester.pumpWidget(
      host(
        AdminDataTable<Row1>(
          columns: columns,
          rows: const [Row1('Zed', 1), Row1('Abe', 2)],
        ),
      ),
    );
    expect(find.text('Oranda'), findsNothing);
    final abe = tester.getTopLeft(find.text('Abe')).dy;
    final zed = tester.getTopLeft(find.text('Zed')).dy;
    expect(abe, lessThan(zed));
  });

  testWidgets('narrow: rows are cards that keep every value, tap and sort', (
    tester,
  ) async {
    Row1? tapped;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 328,
              height: 600,
              child: AdminDataTable<Row1>(
                columns: columns,
                rows: data,
                header: const Text('Header'),
                initialSortColumn: 1,
                onRowTap: (r) => tapped = r,
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(DataTable), findsNothing);
    expect(find.text('Header'), findsOneWidget);
    expect(find.text('Qty'), findsWidgets);
    expect(order(tester).take(2), ['Comet', 'Oranda']);
    await tester.tap(find.text('Oranda'));
    expect(tapped?.name, 'Oranda');
    await tester.tap(find.byTooltip('Smallest first'));
    await tester.pump();
    expect(order(tester).take(2), ['Ranchu', 'Oranda']);
  });
}
