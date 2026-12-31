import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/admin/widgets/admin_list_tile.dart';
import 'package:material_ui/material_ui.dart';

Future<void> pump(WidgetTester tester, double width) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: width,
          child: AdminListTile(
            leading: const SizedBox(width: 132, height: 64),
            title: const Text('Title'),
            actions: [
              for (var i = 0; i < 4; i++)
                IconButton(
                  tooltip: 'Action $i',
                  icon: const Icon(Icons.edit),
                  onPressed: () {},
                ),
            ],
          ),
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('phone: the buttons are below the text', (tester) async {
    await pump(tester, 320);
    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.byTooltip('Action 0')).dy,
      greaterThan(tester.getBottomLeft(find.text('Title')).dy),
    );
    expect(tester.getRect(find.byTooltip('Action 3')).right, lessThan(321));
  });

  testWidgets('wide: the buttons are beside the text', (tester) async {
    await pump(tester, 800);
    expect(
      tester.getCenter(find.byTooltip('Action 0')).dy,
      moreOrLessEquals(tester.getCenter(find.text('Title')).dy, epsilon: 24),
    );
  });
}
