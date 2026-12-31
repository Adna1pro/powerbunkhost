import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthException implements Exception {
  const AuthException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Real login: Google (main) and email + password.
///
/// If the device is still signed in anonymously (the old test login), the
/// new login is LINKED to that account, so its chargers are kept. If the
/// Google account / email already has an account, we log in to that one.
class AuthService {
  AuthService({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;
  static bool _googleReady = false;

  /// Asks Google again (account chooser) and returns a fresh credential, or
  /// null if the user closed the chooser. Used to confirm "Delete account".
  static Future<AuthCredential?> freshGoogleCredential() async {
    final GoogleSignIn gs = GoogleSignIn.instance;
    try {
      if (!_googleReady) {
        await gs.initialize();
        _googleReady = true;
      }
      final GoogleSignInAccount account = await gs.authenticate();
      final String? idToken = account.authentication.idToken;
      try {
        await gs.signOut();
      } catch (_) {}
      return idToken == null
          ? null
          : GoogleAuthProvider.credential(idToken: idToken);
    } on GoogleSignInException catch (e) {
      debugPrint('Google re-auth: ${e.code.name} ${e.description}');
      return null;
    }
  }

  /// true = signed in, false = the user closed the Google chooser.
  Future<bool> signInWithGoogle() async {
    final GoogleSignIn gs = GoogleSignIn.instance;
    try {
      if (!_googleReady) {
        await gs.initialize();
        _googleReady = true;
      }
      final GoogleSignInAccount account = await gs.authenticate();
      final String? idToken = account.authentication.idToken;
      if (idToken == null) {
        throw const AuthException(
            "Couldn't read your Google account. Please try again.");
      }
      final AuthCredential cred = GoogleAuthProvider.credential(idToken: idToken);
      try {
        await gs.signOut(); // so the account chooser shows every time
      } catch (_) {}
      await _signInOrLink(cred);
      return true;
    } on GoogleSignInException catch (e) {
      debugPrint('Google sign-in: ${e.code.name} ${e.description}');
      if (e.code.name == 'canceled') return false;
      throw const AuthException(
          "Couldn't open Google sign-in. Please try again.");
    } on FirebaseAuthException catch (e) {
      throw _map(e);
    } on AuthException {
      rethrow;
    } catch (e) {
      debugPrint('Google sign-in failed: $e');
      throw const AuthException(
          "Couldn't open Google sign-in. Please try again.");
    }
  }

  Future<void> signUpWithEmail({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final User? cur = _auth.currentUser;
      if (cur != null && cur.isAnonymous) {
        await cur.linkWithCredential(
          EmailAuthProvider.credential(email: email, password: password),
        );
      } else {
        await _auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
      }
      await _auth.currentUser?.updateDisplayName(name);
      await _auth.currentUser?.reload();
    } on FirebaseAuthException catch (e) {
      if (e.code == 'email-already-in-use' ||
          e.code == 'credential-already-in-use') {
        throw const AuthException(
            'An account with this email already exists. Log in instead.');
      }
      throw _map(e);
    }
  }

  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      await _auth.signInWithEmailAndPassword(email: email, password: password);
    } on FirebaseAuthException catch (e) {
      throw _map(e);
    }
  }

  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      throw _map(e);
    }
  }

  Future<void> signOut() async {
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
    await _auth.signOut();
  }

  Future<void> _signInOrLink(AuthCredential cred) async {
    final User? cur = _auth.currentUser;
    if (cur != null) {
      try {
        await cur.linkWithCredential(cred);
        return;
      } on FirebaseAuthException catch (e) {
        if (e.code == 'credential-already-in-use' ||
            e.code == 'email-already-in-use') {
          // Signed in with a number: stay in that account.
          if (!cur.isAnonymous) {
            throw const AuthException(
              'This Google account belongs to another Powerbunk account. '
              'Please choose a different one.',
            );
          }
          // That account already exists: log in to it.
          await _auth.signInWithCredential(e.credential ?? cred);
          return;
        }
        rethrow;
      }
    }
    await _auth.signInWithCredential(cred);
  }

  AuthException _map(FirebaseAuthException e) {
    debugPrint('Auth error: ${e.code} ${e.message}');
    switch (e.code) {
      case 'invalid-email':
        return const AuthException("That email doesn't look right.");
      case 'weak-password':
        return const AuthException(
            'Choose a stronger password (at least 6 characters).');
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
      case 'invalid-login-credentials':
        return const AuthException('Email or password is incorrect.');
      case 'user-disabled':
        return const AuthException('This account has been disabled.');
      case 'too-many-requests':
        return const AuthException(
            'Too many attempts. Please wait a few minutes and try again.');
      case 'network-request-failed':
        return const AuthException('No internet connection. Please try again.');
      case 'account-exists-with-different-credential':
        return const AuthException(
            'This email already has an account with a different sign-in '
                'method. Log in with your email and password.');
      case 'operation-not-allowed':
        return const AuthException(
            'This sign-in method is switched off in Firebase. Enable it in '
                'Authentication > Sign-in method.');
      default:
        return AuthException("Couldn't sign in (${e.code}). Please try again.");
    }
  }
}
