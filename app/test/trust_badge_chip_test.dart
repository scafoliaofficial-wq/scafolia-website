import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/catalog/widgets/trust_badge_chip.dart';
import 'package:material_ui/material_ui.dart';

Widget host(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  test('icons match known badges, any case; unknown gets a generic icon', () {
    expect(
      trustBadgeIcon('Quarantined (30-Day Protocol)'),
      Icons.health_and_safety_outlined,
    );
    expect(trustBadgeIcon('CAPTIVE-BRED'), Icons.eco_outlined);
    expect(trustBadgeIcon('Limited Import'), Icons.flight_land_outlined);
    expect(trustBadgeIcon('Award winner'), Icons.verified_outlined);
  });

  testWidgets('chip shows its label', (tester) async {
    await tester.pumpWidget(host(const TrustBadgeChip(label: 'Captive-Bred')));
    expect(find.text('Captive-Bred'), findsOneWidget);
    expect(find.byIcon(Icons.eco_outlined), findsOneWidget);
  });

  testWidgets('row shows every badge and skips blanks', (tester) async {
    await tester.pumpWidget(
      host(
        const TrustBadgeRow(
          badges: ['Captive-Bred', '  ', '', 'Limited Import'],
        ),
      ),
    );
    expect(find.byType(TrustBadgeChip), findsNWidgets(2));
  });

  testWidgets('empty row renders nothing', (tester) async {
    await tester.pumpWidget(host(const TrustBadgeRow(badges: [])));
    expect(find.byType(TrustBadgeChip), findsNothing);
  });

  testWidgets('a very long label does not overflow a narrow space', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        const SizedBox(
          width: 120,
          child: TrustBadgeRow(
            badges: ['An extremely long certification label that keeps going'],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
