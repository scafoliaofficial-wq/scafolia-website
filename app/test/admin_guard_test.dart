import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/core/router.dart';
import 'package:goldfish_aquarium/features/admin/admin_guard.dart';
import 'package:goldfish_aquarium/features/admin/admin_login_page.dart';
import 'package:goldfish_aquarium/features/admin/leads/leads_page.dart';
import 'package:goldfish_aquarium/features/admin/mfa_repository.dart';
import 'package:goldfish_aquarium/main.dart';

import 'helpers.dart';

class State {
  String? user = 'u1';
  bool admin = true;
  bool failCheck = false;
  MfaState mfa = MfaState.verified;
  int adminCalls = 0;

  AdminGate get gate => AdminGate(
    userId: () => user,
    fetchIsAdmin: () async {
      adminCalls++;
      if (failCheck) throw Exception('offline');
      return admin;
    },
    mfaState: () => mfa,
  );
}

Future<String?> go(AdminGate g, String location) =>
    g.redirectFor(Uri.parse(location));

void main() {
  test('public pages are never redirected', () async {
    final g = (State()..user = null).gate;
    expect(await go(g, '/'), isNull);
    expect(await go(g, '/catalog'), isNull);
    expect(await go(g, '/administrator'), isNull);
  });

  test('the login page is always reachable', () async {
    expect(await go((State()..user = null).gate, '/admin/login'), isNull);
    expect(await go(State().gate, '/admin/login'), isNull);
  });

  test('signed out -> login, remembering the page', () async {
    final g = (State()..user = null).gate;
    expect(await go(g, '/admin/leads'), '/admin/login?from=%2Fadmin%2Fleads');
    expect(await go(g, '/admin'), '/admin/login?from=%2Fadmin');
  });

  test('signed in but not an admin -> home, even without two-step', () async {
    final s = State()
      ..admin = false
      ..mfa = MfaState.needsEnrollment;
    expect(await go(s.gate, '/admin'), '/');
    expect(await go(s.gate, '/admin/mfa/enroll'), '/');
  });

  test('admin check failing keeps the admin area closed', () async {
    final s = State()..failCheck = true;
    expect(await go(s.gate, '/admin'), '/');
  });

  test(
    'two-step is off: admins without an authenticator go straight in',
    () async {
      final s = State()..mfa = MfaState.needsEnrollment;
      expect(await go(s.gate, '/admin/orders'), isNull);
      expect(await go(s.gate, '/admin/mfa/enroll'), '/admin');
    },
  );

  test('two-step is off: no code page for admins either', () async {
    final s = State()..mfa = MfaState.needsChallenge;
    expect(await go(s.gate, '/admin/inventory'), isNull);
    expect(await go(s.gate, '/admin/mfa'), '/admin');
  });

  test(
    'verified admin opens admin pages but is bounced off the code pages',
    () async {
      final g = State().gate;
      expect(await go(g, '/admin'), isNull);
      expect(await go(g, '/admin/theme'), isNull);
      expect(await go(g, '/admin/mfa'), '/admin');
      expect(await go(g, '/admin/mfa/enroll'), '/admin');
    },
  );

  test('the return address never points at the login or code pages', () async {
    final s = State()
      ..user = null
      ..mfa = MfaState.signedOut;
    expect(await go(s.gate, '/admin/mfa'), '/admin/login?from=%2Fadmin');
  });

  test(
    'is_admin() is asked once per user and again for a different user',
    () async {
      final s = State();
      final g = s.gate;
      await go(g, '/admin');
      await go(g, '/admin/leads');
      expect(s.adminCalls, 1);
      s.user = 'u2';
      await go(g, '/admin');
      expect(s.adminCalls, 2);
      g.reset();
      await go(g, '/admin');
      expect(s.adminCalls, 3);
    },
  );

  test('a failed check is retried next time, not cached', () async {
    final s = State()..failCheck = true;
    final g = s.gate;
    await go(g, '/admin');
    s.failCheck = false;
    expect(await go(g, '/admin'), isNull);
    expect(s.adminCalls, 2);
  });

  testWidgets('router: signed-out visitor to /admin lands on the login page', (
    tester,
  ) async {
    final s = State()..user = null;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...fakeBackendOverrides(),
          adminGateProvider.overrideWithValue(s.gate),
        ],
        child: const GoldfishApp(),
      ),
    );
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(
      tester.element(find.byType(GoldfishApp)),
    );
    c.read(routerProvider).go('/admin/leads');
    await tester.pumpAndSettle();
    expect(find.byType(AdminLoginPage), findsOneWidget);
  });

  testWidgets('router: signing out while inside the admin area kicks you out', (
    tester,
  ) async {
    final s = State();
    final changes = StreamController<Object?>.broadcast();
    addTearDown(changes.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...fakeBackendOverrides(),
          adminGateProvider.overrideWithValue(s.gate),
          authChangesProvider.overrideWithValue(changes.stream),
        ],
        child: const GoldfishApp(),
      ),
    );
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(
      tester.element(find.byType(GoldfishApp)),
    );
    c.read(routerProvider).go('/admin/leads');
    await tester.pumpAndSettle();
    expect(find.byType(LeadsPage), findsOneWidget);

    s.user =
        null; // signed out (e.g. session expired or signed out in another tab)
    changes.add(null);
    await tester.pumpAndSettle();
    expect(find.byType(LeadsPage), findsNothing);
    expect(find.byType(AdminLoginPage), findsOneWidget);
  });
}
