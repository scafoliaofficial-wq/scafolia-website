import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/cms/portfolio_page.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

final projects = [
  {
    'id': '1',
    'title': 'Reef Wall',
    'style': 'marine_reef',
    'tank_size': '6ft',
    'description': 'A big reef',
  },
  {'id': '2', 'title': 'Green Dutch', 'style': 'dutch'},
];

Future<void> pump(WidgetTester tester, {bool fail = false}) async {
  await tester.binding.setSurfaceSize(const Size(1000, 1200));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: fakeBackendOverrides(
        cmsFetch: (table, {publishedOnly = false}) async {
          if (fail) throw Exception('boom');
          return table == 'portfolio_projects' ? projects : [];
        },
      ),
      child: const MaterialApp(home: Scaffold(body: PortfolioPage())),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows every project with style chips', (tester) async {
    await pump(tester);
    expect(find.text('Reef Wall'), findsOneWidget);
    expect(find.text('Green Dutch'), findsOneWidget);
    // Only styles that have projects get a filter chip.
    for (final label in ['All', 'Dutch', 'Marine Reef']) {
      expect(find.widgetWithText(ChoiceChip, label), findsOneWidget);
    }
    expect(find.widgetWithText(ChoiceChip, 'Iwagumi'), findsNothing);
  });

  testWidgets('a style chip filters the grid', (tester) async {
    await pump(tester);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Marine Reef'));
    await tester.pumpAndSettle();
    expect(find.text('Reef Wall'), findsOneWidget);
    expect(find.text('Green Dutch'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Dutch'));
    await tester.pumpAndSettle();
    expect(find.text('Green Dutch'), findsOneWidget);
    expect(find.text('Reef Wall'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
    await tester.pumpAndSettle();
    expect(find.text('Green Dutch'), findsOneWidget);
  });

  testWidgets('tapping a project opens the detail dialog, Close dismisses it', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key('project-1')));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.text('A big reef'), findsOneWidget);
    expect(find.text('Marine Reef · 6ft'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('load failure shows retry', (tester) async {
    await pump(tester, fail: true);
    expect(find.text('Could not load projects.'), findsOneWidget);
  });
}
