import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/leads/callback_sheet.dart';
import 'package:goldfish_aquarium/features/leads/inquiry_repository.dart';
import 'package:material_ui/material_ui.dart';

Future<List<Map<String, dynamic>>> openSheet(WidgetTester tester) async {
  final rows = <Map<String, dynamic>>[];
  await tester.binding.setSurfaceSize(const Size(800, 1400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        inquiryRepositoryProvider.overrideWithValue(
          InquiryRepository((row) async => rows.add(row)),
        ),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showCallbackSheet(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return rows;
}

void main() {
  testWidgets('empty form shows errors and saves nothing', (tester) async {
    final rows = await openSheet(tester);
    await tester.tap(find.text('Request callback').last);
    await tester.pump();
    expect(find.text('Please enter your name'), findsOneWidget);
    expect(rows, isEmpty);
  });

  testWidgets('valid form saves a callback lead and shows success', (
    tester,
  ) async {
    final rows = await openSheet(tester);
    await tester.enterText(find.widgetWithText(TextFormField, 'Name'), 'Ravi');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'WhatsApp number'),
      '9876543210',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Request callback'));
    await tester.pumpAndSettle();
    expect(rows.single['source'], 'callback');
    expect(rows.single['name'], 'Ravi');
    expect(find.byKey(const Key('callback-success')), findsOneWidget);
  });
}
