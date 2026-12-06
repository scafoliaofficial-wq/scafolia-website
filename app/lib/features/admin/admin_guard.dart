import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase_client.dart';
import 'mfa_repository.dart';

/// Decides who may open `/admin/*` pages (ADM-03).
///
/// Order of checks, for every admin page except the login page:
///   1. signed in?            no  -> /admin/login
///   2. is_admin() is true?   no  -> / (home)
///   3. two-step status       needs setup -> /admin/mfa/enroll, needs code -> /admin/mfa
///
/// This only decides what the app *shows*. The database's row-level security
/// (is_admin()) is what actually protects the data.
class AdminGate {
  AdminGate({
    required this.userId,
    required this.fetchIsAdmin,
    required this.mfaState,
  });

  /// Id of the signed-in user, or null.
  final String? Function() userId;

  /// Calls the database's `is_admin()`.
  final Future<bool> Function() fetchIsAdmin;
  final MfaState Function() mfaState;

  String? _cachedFor;
  bool _cachedIsAdmin = false;

  /// Whether the signed-in user is an admin. Cached per user so moving between
  /// admin pages does not call the database every time; a failed check is not cached.
  Future<bool> isAdmin() async {
    final id = userId();
    if (id == null) return false;
    if (_cachedFor == id) return _cachedIsAdmin;
    final result = await fetchIsAdmin();
    _cachedFor = id;
    _cachedIsAdmin = result;
    return result;
  }

  /// Drops the cached answer (after sign-out or sign-in as someone else).
  void reset() => _cachedFor = null;

  /// The redirect for [location], or null to let the page open.
  Future<String?> redirectFor(Uri location) async {
    final path = location.path;
    if (path != '/admin' && !path.startsWith('/admin/')) return null;
    if (path == '/admin/login') return null;

    if (userId() == null) {
      return Uri(
        path: '/admin/login',
        queryParameters: {'from': _from(location)},
      ).toString();
    }

    bool admin;
    try {
      admin = await isAdmin();
    } catch (_) {
      admin = false; // could not confirm: do not open the admin area
    }
    if (!admin) return '/';

    final onMfaPage = path == '/admin/mfa' || path == '/admin/mfa/enroll';
    switch (mfaState()) {
      case MfaState.signedOut:
        return Uri(
          path: '/admin/login',
          queryParameters: {'from': _from(location)},
        ).toString();
      // Two-step verification is switched off (owner's decision): a signed-in
      // admin goes straight in. To bring it back, restore the redirects to
      // /admin/mfa/enroll (needsEnrollment) and /admin/mfa (needsChallenge).
      case MfaState.needsEnrollment:
      case MfaState.needsChallenge:
      case MfaState.verified:
        return onMfaPage ? '/admin' : null;
    }
  }

  /// Where to come back to after login / code check (never the auth pages).
  static String _from(Uri location) {
    final p = location.path;
    if (p == '/admin/login' || p.startsWith('/admin/mfa')) return '/admin';
    return location.hasQuery
        ? '${location.path}?${location.query}'
        : location.path;
  }
}

final adminGateProvider = Provider<AdminGate>((ref) {
  // Everything is looked up when called, not when built, so creating the
  // router never needs Supabase to be set up (tests).
  return AdminGate(
    userId: () => ref.read(supabaseClientProvider).auth.currentUser?.id,
    fetchIsAdmin: () async =>
        (await ref.read(supabaseClientProvider).rpc('is_admin')) == true,
    mfaState: () => ref.read(mfaRepositoryProvider).state(),
  );
});

/// Emits whenever someone signs in, signs out or their session changes.
/// Falls back to "never" if Supabase is not set up (tests).
final authChangesProvider = Provider<Stream<Object?>>((ref) {
  try {
    return ref.watch(supabaseClientProvider).auth.onAuthStateChange;
  } catch (_) {
    return const Stream<Object?>.empty();
  }
});

/// True when the signed-in user is an admin (cached per user, see [AdminGate]).
/// Use it to show or hide admin-only UI; the router guard already protects pages.
final isAdminProvider = FutureProvider<bool>(
  (ref) => ref.watch(adminGateProvider).isAdmin(),
);

/// Tells go_router to re-run its redirect when auth changes.
class AuthRefresh extends ChangeNotifier {
  AuthRefresh(Stream<Object?> changes, {VoidCallback? onChange}) {
    _sub = changes.listen((_) {
      onChange?.call();
      notifyListeners();
    });
  }

  late final StreamSubscription<Object?> _sub;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
