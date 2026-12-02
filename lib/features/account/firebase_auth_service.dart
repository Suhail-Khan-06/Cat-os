import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../core/cloud/firebase_config.dart';
import 'auth_service.dart';

/// [AuthService] on Firebase Authentication (email/password + Google).
/// Only constructed when [FirebaseConfig.isConfigured] and Firebase has been
/// initialised in `main()`.
class FirebaseAuthService implements AuthService {
  FirebaseAuthService({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;
  static Future<void>? _googleInit;

  @override
  bool get isConfigured => true;

  @override
  AuthUser? get currentUser => _map(_auth.currentUser);

  @override
  Stream<AuthUser?> userChanges() => _auth.authStateChanges().map(_map);

  static AuthUser? _map(User? u) {
    if (u == null) return null;
    final ids = u.providerData.map((p) => p.providerId).toSet();
    return AuthUser(
      uid: u.uid,
      email: u.email,
      displayName: u.displayName,
      usesGoogle: ids.contains('google.com'),
      usesPassword: ids.contains('password'),
      emailVerified: u.emailVerified,
    );
  }

  @override
  Future<void> signInWithEmail(String email, String password) => _guard(
        () => _auth.signInWithEmailAndPassword(
            email: email.trim(), password: password),
      );

  @override
  Future<void> registerWithEmail(String email, String password) => _guard(
        () => _auth.createUserWithEmailAndPassword(
            email: email.trim(), password: password),
      );

  @override
  Future<void> sendPasswordReset(String email) =>
      _guard(() => _auth.sendPasswordResetEmail(email: email.trim()));

  @override
  Future<void> sendEmailVerification() => _guard(() async {
        final user = _auth.currentUser;
        if (user == null) throw const AuthFailure('You are not signed in.');
        await user.sendEmailVerification();
      });

  @override
  Future<bool> refreshEmailVerified() => _guard(() async {
        await _auth.currentUser?.reload();
        return _auth.currentUser?.emailVerified ?? false;
      });

  @override
  Future<void> signInWithGoogle() => _guard(() async {
        final credential = await _googleCredential();
        await _auth.signInWithCredential(credential);
      });

  Future<AuthCredential> _googleCredential() async {
    if (!FirebaseConfig.googleConfigured) {
      throw const AuthFailure(
          'Google sign-in is not configured in this build (missing GOOGLE_WEB_CLIENT_ID).');
    }
    final google = GoogleSignIn.instance;
    _googleInit ??= google.initialize(serverClientId: FirebaseConfig.googleWebClientId);
    await _googleInit;
    if (!google.supportsAuthenticate()) {
      throw const AuthFailure('Google sign-in is not available on this device.');
    }
    final account = await google.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null) {
      throw const AuthFailure(
          'Google did not return an ID token. Check the web client ID in firebase.json.');
    }
    return GoogleAuthProvider.credential(idToken: idToken);
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Not signed in with Google, or Google was never initialised.
    }
  }

  @override
  Future<void> reauthenticate({String? password}) => _guard(() async {
        final user = _auth.currentUser;
        if (user == null) throw const AuthFailure('You are not signed in.');
        final google = user.providerData.any((p) => p.providerId == 'google.com');
        final AuthCredential credential;
        if (google) {
          credential = await _googleCredential();
        } else {
          final email = user.email;
          if (email == null || password == null || password.isEmpty) {
            throw const AuthFailure('Enter your password to continue.');
          }
          credential = EmailAuthProvider.credential(email: email, password: password);
        }
        await user.reauthenticateWithCredential(credential);
      });

  @override
  Future<void> deleteAccount() => _guard(() async {
        final user = _auth.currentUser;
        // Must not look like success: the caller would report it as deleted.
        if (user == null) throw const AuthFailure('You are not signed in.');
        await user.delete();
        try {
          await GoogleSignIn.instance.signOut();
        } catch (_) {}
      });

  /// Runs [action] and converts SDK exceptions to [AuthFailure] /
  /// [AuthCancelled] with plain-language messages.
  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on AuthFailure {
      rethrow;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw const AuthCancelled();
      }
      throw AuthFailure(
          'Google sign-in failed (${e.code.name}). If this keeps happening, check the SHA-1 '
          'fingerprint and web client ID in the Firebase project.');
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(friendlyAuthMessage(e.code), code: e.code);
    } on TimeoutException {
      throw const AuthFailure('The request timed out. Check your connection and try again.');
    }
  }
}
