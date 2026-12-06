import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/leads/contact_page.dart';
import 'package:goldfish_aquarium/features/leads/inquiry_repository.dart';
import 'package:material_ui/material_ui.dart';

Future<List<Map<String, dynamic>>> pump(
  WidgetTester tester, {
  Object? failWith,
  String? service,
}) async {
  final rows = <Map<String, dynamic>>[];
  await tester.binding.setSurfaceSize(const Size(800, 1400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        inquiryRepositoryProvider.overrideWithValue(
          InquiryRepository((row) async {
            if (failWith != null) throw failWith;
            rows.add(row);
          }),
        ),
      ],
      child: MaterialApp(
        home: Scaffold(body: ContactPage(initialService: service)),
      ),
    ),
  );
  return rows;
}

Future<void> fill(
  WidgetTester tester, {
  String name = 'Asha',
  String phone = '+91 98765 43210',
}) async {
  await tester.enterText(find.widgetWithText(TextFormField, 'Name'), name);
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Phone / WhatsApp'),
    phone,
  );
}

void main() {
  testWidgets('shows validation errors and sends nothing when empty', (
    tester,
  ) async {
    final rows = await pump(tester);
    await tester.tap(find.text('Send request'));
    await tester.pump();
    expect(find.text('Please enter your name'), findsOneWidget);
    expect(find.text('Please enter your phone number'), findsOneWidget);
    expect(rows, isEmpty);
  });

  testWidgets('valid form saves the lead and shows success', (tester) async {
    final rows = await pump(tester);
    await fill(tester);
    await tester.tap(find.text('Send request'));
    await tester.pumpAndSettle();
    expect(rows.single['name'], 'Asha');
    expect(rows.single['source'], 'inquiry');
    expect(find.byKey(const Key('inquiry-success')), findsOneWidget);
  });

  testWidgets('filled decoy field shows success but saves nothing', (
    tester,
  ) async {
    final rows = await pump(tester);
    await fill(tester);
    final decoy = tester.widget<TextFormField>(
      find.byKey(const Key('inquiry-honeypot'), skipOffstage: false),
    );
    decoy.controller!.text = 'spam';
    await tester.tap(find.text('Send request'));
    await tester.pumpAndSettle();
    expect(rows, isEmpty);
    expect(find.byKey(const Key('inquiry-success')), findsOneWidget);
  });

  testWidgets('rate limit error is shown and the form stays', (tester) async {
    await pump(tester, failWith: Exception('Too many requests'));
    await fill(tester);
    await tester.tap(find.text('Send request'));
    await tester.pumpAndSettle();
    expect(find.textContaining('several requests'), findsOneWidget);
    expect(find.byKey(const Key('inquiry-success')), findsNothing);
  });

  testWidgets('initialService preselects the dropdown', (tester) async {
    await pump(tester, service: 'Maintenance/AMC');
    expect(find.text('Maintenance/AMC'), findsOneWidget);
  });
}
