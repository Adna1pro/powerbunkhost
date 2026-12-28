/// ---------------------------------------------------------------------------
/// OTP service layer.
/// Screens only talk to [OtpService] (injected in main.dart). Nothing in the
/// UI depends on HOW the code is sent or checked.
/// ---------------------------------------------------------------------------
library;

/// true = real SMS codes (built with --dart-define=REAL_OTP=true). Play Store
/// builds must have it; without it the code is always 123456.
const bool kRealOtp = bool.fromEnvironment('REAL_OTP');

abstract class OtpService {
  /// [phoneE164] looks like "+919876543210".
  Future<void> sendOtp(String phoneE164);

  /// true = code correct, false = wrong code.
  /// Throw [OtpRateLimitException] when too many attempts were made.
  Future<bool> verifyOtp(String phoneE164, String code);

  /// DEBUG ONLY: a code the OTP screen types in by itself to simulate SMS
  /// auto-fill. Return null (real services) to switch the simulation off.
  String? get debugAutofillCode;
}

/// Base class for errors the UI knows how to show.
class OtpException implements Exception {
  const OtpException(this.message);
  final String message;

  @override
  String toString() => message;
}

class OtpSendException extends OtpException {
  const OtpSendException([
    super.message = "Couldn't send the code. Please try again.",
  ]);
}

class OtpVerifyException extends OtpException {
  const OtpVerifyException([
    super.message = "Couldn't verify the code. Please try again.",
  ]);
}

class OtpRateLimitException extends OtpException {
  const OtpRateLimitException([
    super.message = 'Too many attempts. Please wait a few minutes and try again.',
  ]);
}

/// Used by the APK until the company API is ready.
class MockOtpService implements OtpService {
  static const String demoCode = '123456';
  static const int _maxWrongAttempts = 5;

  int _wrongAttempts = 0;

  @override
  Future<void> sendOtp(String phoneE164) async {
    await Future<void>.delayed(const Duration(milliseconds: 800));
    _wrongAttempts = 0;
  }

  @override
  Future<bool> verifyOtp(String phoneE164, String code) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (_wrongAttempts >= _maxWrongAttempts) {
      throw const OtpRateLimitException();
    }
    if (code == demoCode) return true;
    _wrongAttempts++;
    return false;
  }

  /// Simulated SMS auto-fill (removed automatically when the real service
  /// returns null here).
  @override
  String? get debugAutofillCode => demoCode;
}

/// TODO: the company's real SMS OTP service goes here.
/// Steps:
///  1. Implement [sendOtp]: call the company's "send OTP" endpoint with the
///     E.164 number. On failure throw [OtpSendException].
///  2. Implement [verifyOtp]: call the "verify OTP" endpoint. Return true or
///     false. If the API says too many attempts, throw [OtpRateLimitException].
///  3. In lib/main.dart replace `MockOtpService()` with `CompanyOtpService()`.
/// No screen needs to change.
class CompanyOtpService implements OtpService {
  @override
  Future<void> sendOtp(String phoneE164) async {
    // TODO: call company send-OTP API.
    throw UnimplementedError('CompanyOtpService.sendOtp not implemented');
  }

  @override
  Future<bool> verifyOtp(String phoneE164, String code) async {
    // TODO: call company verify-OTP API.
    throw UnimplementedError('CompanyOtpService.verifyOtp not implemented');
  }

  @override
  String? get debugAutofillCode => null; // real SMS: no simulation
}