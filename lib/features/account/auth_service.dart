import 'package:flutter/foundation.dart';

/// The signed-in person, as far as the app cares.
@immutable
class AuthUser {
  const AuthUser({
    required this.uid,
    this.email,
    this.displayName,
    this.usesGoogle = false,
    this.usesPassword = false,
    this.emailVerified = false,
  });

  final String uid;
  final String? email;
  final String? displayName;
  final bool usesGoogle;
  final bool usesPassword;
  final bool emailVerified;

  String get label => (email != null && email!.isNotEmpty)
      ? email!
      : (displayName ?? 'Signed in');
}

/// A sign-in problem with a message that is safe to show as is.
class AuthFailure implements Exception {
  const AuthFailure(this.message, {this.code});
  final String message;

  /// The provider's error code, when there is one.
  final String? code;
  @override
  String toString() => 'AuthFailure($message)';
}

/// The person closed the Google account chooser. Not an error to display.
class AuthCancelled implements Exception {
  const AuthCancelled();
}

/// Authentication, behind an interface so the app and tests do not depend on
/// Firebase directly.
abstract class AuthService {
  /// False when the build has no Firebase configuration. The app then runs
  /// exactly as a guest-only app.
  bool get isConfigured;

  AuthUser? get currentUser;

  /// Emits the current user (or null) immediately, then on every change.
  Stream<AuthUser?> userChanges();

  Future<void> signInWithEmail(String email, String password);
  Future<void> registerWithEmail(String email, String password);
  Future<void> signInWithGoogle();
  Future<void> sendPasswordReset(String email);
  Future<void> signOut();

  /// Emails a verification link to the signed-in email/password account.
  Future<void> sendEmailVerification();

  /// Re-reads the account from the server. True once the address is verified.
  Future<bool> refreshEmailVerified();

  /// Proves it is really the account owner (needed before deleting the
  /// account). Email accounts pass [password]; Google accounts ignore it and
  /// show the Google chooser.
  Future<void> reauthenticate({String? password});

  /// Permanently deletes the signed-in account. Call [reauthenticate] first.
  Future<void> deleteAccount();
}

/// Used when Firebase is not configured and in tests.
class UnconfiguredAuthService implements AuthService {
  const UnconfiguredAuthService();

  static const _msg = 'Cloud sync is not set up in this build.';

  @override
  bool get isConfigured => false;

  @override
  AuthUser? get currentUser => null;

  @override
  Stream<AuthUser?> userChanges() => Stream<AuthUser?>.value(null);

  @override
  Future<void> signInWithEmail(String email, String password) =>
      Future.error(const AuthFailure(_msg));

  @override
  Future<void> registerWithEmail(String email, String password) =>
      Future.error(const AuthFailure(_msg));

  @override
  Future<void> signInWithGoogle() => Future.error(const AuthFailure(_msg));

  @override
  Future<void> sendPasswordReset(String email) =>
      Future.error(const AuthFailure(_msg));

  @override
  Future<void> signOut() async {}

  @override
  Future<void> sendEmailVerification() =>
      Future.error(const AuthFailure(_msg));

  @override
  Future<bool> refreshEmailVerified() async => false;

  @override
  Future<void> reauthenticate({String? password}) =>
      Future.error(const AuthFailure(_msg));

  @override
  Future<void> deleteAccount() => Future.error(const AuthFailure(_msg));
}

/// Plain-language text for Firebase Auth error codes.
String friendlyAuthMessage(String code) {
  switch (code) {
    case 'invalid-email':
      return 'That email address does not look right.';
    case 'user-not-found':
    case 'wrong-password':
    case 'invalid-credential':
    case 'invalid-login-credentials':
      return 'Email or password is incorrect.';
    case 'email-already-in-use':
      return 'An account with this email already exists. Sign in instead.';
    case 'weak-password':
      return 'Choose a password with at least 6 characters.';
    case 'user-disabled':
      return 'This account has been disabled.';
    case 'too-many-requests':
      return 'Too many attempts. Wait a few minutes and try again.';
    case 'network-request-failed':
      return 'No connection. Check your internet and try again.';
    case 'user-mismatch':
      return 'Choose the same account you are signed in with.';
    case 'user-token-expired':
      return 'Your sign-in has expired. Sign out and sign in again.';
    case 'requires-recent-login':
      return 'For security, sign in again and retry.';
    case 'operation-not-allowed':
      return 'This sign-in method is not enabled in the Firebase console yet.';
    case 'account-exists-with-different-credential':
      return 'This email is already registered with a different sign-in method.';
    default:
      return 'Sign-in failed ($code). Please try again.';
  }
}
