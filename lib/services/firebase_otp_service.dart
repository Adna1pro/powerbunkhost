import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:powerbunkhost/services/otp_service.dart';

/// Real phone login using Firebase Authentication.
/// Only for a Play Store build without the team's server.
class FirebaseOtpService implements OtpService {
  FirebaseOtpService({FirebaseAuth? auth})
    : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  String? _verificationId; // the "receipt" for this attempt
  int? _resendToken; // lets Firebase resend to the same number
  String? _lastPhone;
  bool _autoSignedIn = false; // Android sometimes verifies by itself

  @override
  Future<void> sendOtp(String phoneE164) async {
    _autoSignedIn = false;
    _verificationId = null;
    // A resend token only works for the same number.
    if (_lastPhone != phoneE164) _resendToken = null;
    _lastPhone = phoneE164;

    final done = Completer<void>();

    try {
      await _auth.verifyPhoneNumber(
        phoneNumber: phoneE164,
        timeout: const Duration(seconds: 60),
        forceResendingToken: _resendToken,
        // Android can sign the user in without typing the code.
        verificationCompleted: (PhoneAuthCredential cred) async {
          try {
            await _useCredential(cred);
            _autoSignedIn = true;
          } catch (e) {
            debugPrint('Auto sign-in failed: $e');
          }
          if (!done.isCompleted) done.complete();
        },
        verificationFailed: (FirebaseAuthException e) {
          debugPrint('verifyPhoneNumber failed: ${e.code} ${e.message}');
          if (!done.isCompleted) done.completeError(_sendError(e));
        },
        codeSent: (String id, int? token) {
          _verificationId = id;
          _resendToken = token;
          if (!done.isCompleted) done.complete();
        },
        codeAutoRetrievalTimeout: (String id) {
          _verificationId = id;
        },
      );
    } on FirebaseAuthException catch (e) {
      debugPrint('verifyPhoneNumber threw: ${e.code} ${e.message}');
      throw _sendError(e);
    }

    return done.future;
  }

  @override
  Future<bool> verifyOtp(String phoneE164, String code) async {
    if (_autoSignedIn) return true;

    final id = _verificationId;
    if (id == null) {
      throw const OtpVerifyException(
        'Please request a new code and try again.',
      );
    }

    try {
      final cred = PhoneAuthProvider.credential(
        verificationId: id,
        smsCode: code,
      );
      await _useCredential(cred);
      return true;
    } on FirebaseAuthException catch (e) {
      debugPrint('verifyOtp failed: ${e.code} ${e.message}');
      switch (e.code) {
        case 'invalid-verification-code':
          return false; // wrong code: UI shakes and turns red
        case 'session-expired':
        case 'code-expired':
          throw const OtpVerifyException(
            'That code has expired. Tap resend for a new one.',
          );
        case 'too-many-requests':
          throw const OtpRateLimitException();
        default:
          throw OtpVerifyException(
            "Couldn't verify the code (${e.code}). Please try again.",
          );
      }
    }
  }

  /// Adds the phone to the guest account (same uid: saved chargers and
  /// vehicles stay). If the number already has an account, signs in to it.
  Future<void> _useCredential(PhoneAuthCredential cred) async {
    final User? u = _auth.currentUser;
    if (u == null) {
      await _auth.signInWithCredential(cred);
      return;
    }
    try {
      await u.linkWithCredential(cred);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'credential-already-in-use' ||
          e.code == 'provider-already-linked' ||
          e.code == 'account-exists-with-different-credential') {
        await _auth.signInWithCredential(
          (e.credential as PhoneAuthCredential?) ?? cred,
        );
      } else {
        rethrow;
      }
    }
  }

  /// Real SMS: no auto-fill simulation, no yellow demo hint.
  @override
  String? get debugAutofillCode => null;
  @override
  String? get testNote => null;

  OtpException _sendError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-phone-number':
        return const OtpSendException(
          "That number doesn't look right. Please check it.",
        );
      case 'too-many-requests':
      case 'quota-exceeded':
        return const OtpRateLimitException();
      case 'network-request-failed':
        return const OtpSendException(
          'No internet connection. Please try again.',
        );
      default:
        // Shows Firebase's real error code so we can fix the cause.
        return OtpSendException(
          "Couldn't send the code (${e.code}). Please try again.",
        );
    }
  }
}
