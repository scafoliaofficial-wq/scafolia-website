import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase_client.dart';

/// A freshly started authenticator-app (TOTP) enrollment, not yet confirmed.
class MfaEnrollment {
  const MfaEnrollment({
    required this.factorId,
    required this.secret,
    required this.uri,
  });

  final String factorId;

  /// Key to type into an authenticator app. Treat as sensitive: never log it.
  final String secret;

  /// `otpauth://` link that authenticator apps understand. Also sensitive.
  final String uri;
}

/// Where the signed-in person stands with two-step verification.
enum MfaState {
  /// Not signed in.
  signedOut,

  /// Signed in, no authenticator app set up yet.
  needsEnrollment,

  /// Has an authenticator app but has not entered a code this session.
  needsChallenge,

  /// Passed the code check for this session.
  verified,
}

/// The code was wrong or expired. [message] is safe to show.
class MfaException implements Exception {
  const MfaException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// A code is exactly 6 digits. Returns an error message or null.
String? validateMfaCode(String? value) {
  final v = (value ?? '').trim();
  if (v.isEmpty) return 'Enter the 6-digit code';
  if (!RegExp(r'^\d{6}$').hasMatch(v)) return 'The code is 6 digits';
  return null;
}

/// TOTP two-step verification for admins.
class MfaRepository {
  MfaRepository({
    required this.enroll,
    required this.verify,
    required this.verifiedFactorId,
    required this.state,
  });

  /// Starts enrollment. Call once per screen visit; each call makes a new
  /// unconfirmed factor on the server.
  final Future<MfaEnrollment> Function() enroll;

  final Future<void> Function(String factorId, String code) verify;

  /// Id of the confirmed authenticator app, or null if there is none.
  final Future<String?> Function() verifiedFactorId;

  final MfaState Function() state;

  /// Confirms [code] for [factorId]; wraps failures in [MfaException].
  Future<void> confirm(String factorId, String code) async {
    try {
      await verify(factorId, code.trim());
    } on AuthException catch (e) {
      if (e.statusCode == '429') {
        throw const MfaException(
          'Too many attempts. Wait a minute and try again.',
        );
      }
      throw const MfaException(
        'That code did not work. Check your app and try again.',
      );
    } catch (_) {
      throw const MfaException(
        'Could not reach the server. Check your connection.',
      );
    }
  }
}

final mfaRepositoryProvider = Provider<MfaRepository>((ref) {
  final auth = ref.watch(supabaseClientProvider).auth;
  return MfaRepository(
    enroll: () async {
      final r = await auth.mfa.enroll(
        factorType: FactorType.totp,
        issuer: 'ScaFolia Admin',
      );
      final totp = r.totp!;
      return MfaEnrollment(factorId: r.id, secret: totp.secret, uri: totp.uri);
    },
    verify: (factorId, code) async {
      await auth.mfa.challengeAndVerify(factorId: factorId, code: code);
    },
    verifiedFactorId: () async {
      final factors = await auth.mfa.listFactors();
      return factors.totp.isEmpty ? null : factors.totp.first.id;
    },
    state: () {
      if (auth.currentSession == null) return MfaState.signedOut;
      final aal = auth.mfa.getAuthenticatorAssuranceLevel();
      if (aal.currentLevel == AuthenticatorAssuranceLevels.aal2) {
        return MfaState.verified;
      }
      if (aal.nextLevel == AuthenticatorAssuranceLevels.aal2) {
        return MfaState.needsChallenge;
      }
      return MfaState.needsEnrollment;
    },
  );
});
