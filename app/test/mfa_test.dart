import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:goldfish_aquarium/features/admin/mfa_pages.dart';
import 'package:goldfish_aquarium/features/admin/mfa_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

class Fake {
  final verified = <(String, String)>[];
  Object? failWith;
  String? factorId = 'f1';
  int enrollCalls = 0;

  MfaRepository get repo => MfaRepository(
    enroll: () async {
      enrollCalls++;
      return const MfaEnrollment(
        factorId: 'new1',
        secret: 'JBSWY3DPEHPK3PXP',
        uri: 'otpauth://totp/x',
      );
    },
    verify: (id, code) async {
      if (failWith != null) throw failWith!;
      verified.add((id, code));
    },
    verifiedFactorId: () async => factorId,
    state: () => MfaState.needsChallenge,
  );
}

Future<void> pump(WidgetTester tester, Fake fake, String start) async {
  final router = GoRouter(
    initialLocation: start,
    routes: [
      GoRoute(path: '/admin', builder: (c, s) => const Text('dashboard')),
      GoRoute(path: '/admin/mfa', builder: (c, s) => const MfaChallengePage()),
      GoRoute(
        path: '/admin/mfa/enroll',
        builder: (c, s) => const MfaEnrollPage(),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [mfaRepositoryProvider.overrideWithValue(fake.repo)],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> submitCode(WidgetTester tester, String code, String button) async {
  await tester.enterText(find.byKey(const Key('mfa-code')), code);
  await tester.tap(find.widgetWithText(FilledButton, button));
  await tester.pumpAndSettle();
}

void main() {
  group('validateMfaCode', () {
    test('accepts exactly 6 digits', () {
      expect(validateMfaCode('123456'), isNull);
      expect(validateMfaCode(' 123456 '), isNull);
    });
    test('rejects empty, short, long and non-digits', () {
      for (final bad in [null, '', '12345', '1234567', '12345a', '12 456']) {
        expect(validateMfaCode(bad), isNotNull, reason: '$bad');
      }
    });
  });

  group('MfaRepository.confirm', () {
    test('trims the code and passes the factor id', () async {
      final f = Fake();
      await f.repo.confirm('f1', ' 123456 ');
      expect(f.verified.single, ('f1', '123456'));
    });
    test(
      'wrong code and rate limit and network get friendly messages',
      () async {
        final f = Fake()
          ..failWith = const AuthException(
            'Invalid TOTP code',
            statusCode: '400',
          );
        await expectLater(
          f.repo.confirm('f1', '000000'),
          throwsA(
            isA<MfaException>().having(
              (e) => e.message,
              'm',
              contains('did not work'),
            ),
          ),
        );
        f.failWith = const AuthException('rate', statusCode: '429');
        await expectLater(
          f.repo.confirm('f1', '000000'),
          throwsA(
            isA<MfaException>().having(
              (e) => e.message,
              'm',
              contains('Too many'),
            ),
          ),
        );
        f.failWith = Exception('socket');
        await expectLater(
          f.repo.confirm('f1', '000000'),
          throwsA(
            isA<MfaException>().having(
              (e) => e.message,
              'm',
              contains('server'),
            ),
          ),
        );
      },
    );
  });

  testWidgets('enroll page shows the key and enrolls once', (tester) async {
    final f = Fake();
    await pump(tester, f, '/admin/mfa/enroll');
    expect(find.text('JBSWY3DPEHPK3PXP'), findsOneWidget);
    expect(f.enrollCalls, 1);
  });

  testWidgets('enroll: a valid code confirms the new factor and continues', (
    tester,
  ) async {
    final f = Fake();
    await pump(tester, f, '/admin/mfa/enroll');
    await submitCode(tester, '123456', 'Verify and continue');
    expect(f.verified.single, ('new1', '123456'));
    expect(find.text('dashboard'), findsOneWidget);
  });

  testWidgets('enroll: short code is rejected before calling the server', (
    tester,
  ) async {
    final f = Fake();
    await pump(tester, f, '/admin/mfa/enroll');
    await submitCode(tester, '123', 'Verify and continue');
    expect(find.text('The code is 6 digits'), findsOneWidget);
    expect(f.verified, isEmpty);
  });

  testWidgets('challenge: right code goes to the dashboard', (tester) async {
    final f = Fake();
    await pump(tester, f, '/admin/mfa');
    await submitCode(tester, '654321', 'Verify');
    expect(f.verified.single, ('f1', '654321'));
    expect(find.text('dashboard'), findsOneWidget);
  });

  testWidgets('challenge: wrong code shows an error and stays', (tester) async {
    final f = Fake()..failWith = const AuthException('bad', statusCode: '400');
    await pump(tester, f, '/admin/mfa');
    await submitCode(tester, '000000', 'Verify');
    expect(find.textContaining('did not work'), findsOneWidget);
    expect(find.text('dashboard'), findsNothing);
  });

  testWidgets('challenge with no authenticator redirects to enrollment', (
    tester,
  ) async {
    final f = Fake()..factorId = null;
    await pump(tester, f, '/admin/mfa');
    expect(find.byType(MfaEnrollPage), findsOneWidget);
  });
}
