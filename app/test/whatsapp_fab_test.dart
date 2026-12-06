import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/core/router.dart';
import 'package:goldfish_aquarium/features/cart/url_opener.dart';
import 'package:goldfish_aquarium/features/cart/whatsapp_link_builder.dart';
import 'package:goldfish_aquarium/features/cart/widgets/whatsapp_fab.dart';
import 'package:goldfish_aquarium/main.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

class Fixture {
  final opened = <Uri>[];
  bool openResult = true;
  bool configured = true;

  List<Override> get overrides => [
    ...fakeBackendOverrides(),
    urlOpenerProvider.overrideWithValue((uri) async {
      opened.add(uri);
      return openResult;
    }),
    whatsAppLinkBuilderProvider.overrideWith((ref) {
      if (!configured) throw StateError('Missing WHATSAPP_NUMBER');
      return WhatsAppLinkBuilder(phone: '919876543210');
    }),
  ];
}

Future<ProviderContainer> pumpApp(
  WidgetTester tester,
  Fixture f, {
  double width = 1280,
}) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(overrides: f.overrides, child: const GoldfishApp()),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(GoldfishApp)));
}

void main() {
  test('hidden only on the cart page', () {
    expect(showWhatsAppFab('/cart'), isFalse);
    for (final p in ['/', '/catalog', '/catalog/koi', '/contact', '/about']) {
      expect(showWhatsAppFab(p), isTrue, reason: p);
    }
  });

  testWidgets(
    'desktop: labelled button; tapping opens a chat with a greeting',
    (tester) async {
      final f = Fixture();
      await pumpApp(tester, f);
      expect(find.text('Chat with us'), findsOneWidget);

      await tester.tap(find.byType(WhatsAppFab));
      await tester.pumpAndSettle();
      final url = f.opened.single;
      expect(url.host, 'wa.me');
      expect(url.path, '/919876543210');
      expect(url.queryParameters['text'], whatsAppGreeting);
    },
  );

  testWidgets('mobile: icon-only button with an accessible name', (
    tester,
  ) async {
    final f = Fixture();
    await pumpApp(tester, f, width: 400);
    expect(find.text('Chat with us'), findsNothing);
    expect(find.byTooltip('Chat on WhatsApp'), findsOneWidget);
  });

  testWidgets('present on every public page except the cart', (tester) async {
    final f = Fixture();
    final c = await pumpApp(tester, f);
    final router = c.read(routerProvider);
    for (final path in [
      '/',
      '/catalog',
      '/portfolio',
      '/amc',
      '/about',
      '/reviews',
      '/contact',
    ]) {
      router.go(path);
      await tester.pumpAndSettle();
      expect(find.byType(WhatsAppFab), findsOneWidget, reason: path);
    }
    router.go('/cart');
    await tester.pumpAndSettle();
    expect(find.byType(WhatsAppFab), findsNothing);
  });

  testWidgets('not shown on admin pages (outside the public shell)', (
    tester,
  ) async {
    final f = Fixture();
    final c = await pumpApp(tester, f);
    c.read(routerProvider).go('/admin/login');
    await tester.pumpAndSettle();
    expect(find.byType(WhatsAppFab), findsNothing);
  });

  testWidgets('no WhatsApp number configured: no button, no crash', (
    tester,
  ) async {
    final f = Fixture()..configured = false;
    await pumpApp(tester, f);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('if WhatsApp cannot be opened the visitor is told', (
    tester,
  ) async {
    final f = Fixture()..openResult = false;
    await pumpApp(tester, f);
    await tester.tap(find.byType(WhatsAppFab));
    await tester.pumpAndSettle();
    expect(find.text('We could not open WhatsApp.'), findsOneWidget);
  });

  test('chatUrl encodes the text', () {
    final b = WhatsAppLinkBuilder(phone: '+91 98765 43210');
    final url = b.chatUrl('Hi & bye #1 🐟');
    expect(url, startsWith('https://wa.me/919876543210?text='));
    expect(Uri.parse(url).queryParameters['text'], 'Hi & bye #1 🐟');
  });
}
