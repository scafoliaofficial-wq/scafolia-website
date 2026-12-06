import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:goldfish_aquarium/core/router.dart';
import 'package:goldfish_aquarium/features/admin/admin_auth_repository.dart';
import 'package:goldfish_aquarium/features/admin/admin_login_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

AdminAuthRepository repo(PasswordSignIn signIn) => AdminAuthRepository(
  signIn: signIn,
  signOut: () async {},
  hasSession: () => false,
);

Future<void> pump(WidgetTester tester, PasswordSignIn signIn) async {
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (c, s) => const AdminLoginPage()),
      GoRoute(path: '/admin', builder: (c, s) => const Text('dashboard')),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [adminAuthRepositoryProvider.overrideWithValue(repo(signIn))],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> fillAndSubmit(WidgetTester tester) async {
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Email'),
    ' admin@shop.test ',
  );
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Password'),
    'secret',
  );
  await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
  await tester.pumpAndSettle();
}

void main() {
  group('safeAdminRedirect', () {
    test('keeps admin paths', () {
      expect(safeAdminRedirect('/admin/leads'), '/admin/leads');
    });
    test('rejects everything else', () {
      expect(safeAdminRedirect(null), '/admin');
      expect(safeAdminRedirect('https://evil.test'), '/admin');
      expect(safeAdminRedirect('//evil.test'), '/admin');
      expect(safeAdminRedirect('/catalog'), '/admin');
      expect(safeAdminRedirect('/admin/login'), '/admin');
      expect(safeAdminRedirect('/admin/mfa/enroll'), '/admin');
    });
  });

  group('AdminAuthRepository', () {
    test('trims the email and passes the password through', () async {
      String? e, p;
      await repo((email, password) async {
        e = email;
        p = password;
      }).signInWithPassword(' a@b.test ', 'pw');
      expect(e, 'a@b.test');
      expect(p, 'pw');
    });

    test('bad credentials -> generic message', () async {
      final r = repo(
        (_, _) async => throw const AuthException(
          'Invalid login credentials',
          statusCode: '400',
        ),
      );
      expect(
        () => r.signInWithPassword('a@b.test', 'x'),
        throwsA(
          isA<AdminAuthException>().having(
            (e) => e.message,
            'message',
            'Incorrect email or password.',
          ),
        ),
      );
    });

    test('rate limited and network failures get their own messages', () async {
      final limited = repo(
        (_, _) async =>
            throw const AuthException('Too many', statusCode: '429'),
      );
      expect(
        () => limited.signInWithPassword('a@b.test', 'x'),
        throwsA(
          isA<AdminAuthException>().having(
            (e) => e.message,
            'm',
            contains('Too many'),
          ),
        ),
      );
      final offline = repo((_, _) async => throw Exception('socket'));
      expect(
        () => offline.signInWithPassword('a@b.test', 'x'),
        throwsA(
          isA<AdminAuthException>().having(
            (e) => e.message,
            'm',
            contains('server'),
          ),
        ),
      );
    });
  });

  testWidgets('empty form shows validation errors', (tester) async {
    var calls = 0;
    await pump(tester, (_, _) async => calls++);
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pump();
    expect(find.text('Enter your email'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);
    expect(calls, 0);
  });

  testWidgets('successful sign in goes to the dashboard', (tester) async {
    await pump(tester, (_, _) async {});
    await fillAndSubmit(tester);
    expect(find.text('dashboard'), findsOneWidget);
  });

  testWidgets('wrong password shows an error and stays on the page', (
    tester,
  ) async {
    await pump(
      tester,
      (_, _) async => throw const AuthException(
        'Invalid login credentials',
        statusCode: '400',
      ),
    );
    await fillAndSubmit(tester);
    expect(find.text('Incorrect email or password.'), findsOneWidget);
    expect(find.text('dashboard'), findsNothing);
  });

  testWidgets('password can be revealed', (tester) async {
    await pump(tester, (_, _) async {});
    TextField field() => tester.widget<TextField>(
      find.descendant(
        of: find.widgetWithText(TextFormField, 'Password'),
        matching: find.byType(TextField),
      ),
    );
    expect(field().obscureText, isTrue);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(field().obscureText, isFalse);
  });
}
