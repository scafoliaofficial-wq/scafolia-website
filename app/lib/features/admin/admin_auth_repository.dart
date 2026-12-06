import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase_client.dart';

/// Sign-in failed. [message] is safe to show to the person.
class AdminAuthException implements Exception {
  const AdminAuthException(this.message);
  final String message;

  @override
  String toString() => message;
}

typedef PasswordSignIn = Future<void> Function(String email, String password);

/// Email + password sign-in for the admin area.
///
/// Being signed in does NOT make someone an admin: the database decides that
/// with `is_admin()` (ADM-03 checks it before showing any admin page).
class AdminAuthRepository {
  AdminAuthRepository({
    required this.signIn,
    required this.signOut,
    required this.hasSession,
  });

  final PasswordSignIn signIn;
  final Future<void> Function() signOut;
  final bool Function() hasSession;

  /// Signs in. Wrong credentials and unknown emails give the same message, so
  /// the form never reveals which emails have accounts.
  Future<void> signInWithPassword(String email, String password) async {
    try {
      await signIn(email.trim(), password);
    } on AuthException catch (e) {
      final status = e.statusCode;
      if (status == '400' ||
          status == '401' ||
          e.message.toLowerCase().contains('invalid')) {
        throw const AdminAuthException('Incorrect email or password.');
      }
      if (status == '429') {
        throw const AdminAuthException(
          'Too many attempts. Please wait a minute and try again.',
        );
      }
      throw const AdminAuthException('Could not sign in. Please try again.');
    } catch (_) {
      throw const AdminAuthException(
        'Could not reach the server. Check your connection.',
      );
    }
  }
}

final adminAuthRepositoryProvider = Provider<AdminAuthRepository>((ref) {
  final auth = ref.watch(supabaseClientProvider).auth;
  return AdminAuthRepository(
    signIn: (email, password) async {
      await auth.signInWithPassword(email: email, password: password);
    },
    signOut: () => auth.signOut(),
    hasSession: () => auth.currentSession != null,
  );
});
