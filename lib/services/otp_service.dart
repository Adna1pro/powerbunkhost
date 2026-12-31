/// ---------------------------------------------------------------------------
/// OTP service layer.
/// Screens only talk to [OtpService] (injected in main.dart). Nothing in the
/// UI depends on HOW the code is sent or checked.
/// ---------------------------------------------------------------------------
library;

/// true = only real codes may be used (built with --dart-define=REAL_OTP=true).
/// Play Store builds must have it. Without it, a build with no server uses the
/// fixed code 123456, and a test server may use its own fixed code.
const bool kRealOtp = bool.fromEnvironment('REAL_OTP');

/// Address of the team's API with its version, e.g. https://host/api/v1.
/// When it is set, that server sends and checks the codes.
const String kOtpApiBase = String.fromEnvironment('POWERBUNK_API_BASE');

/// true = a number only counts once Firebase has it on the login. Only the
/// demo (no server, no SMS) has to take the typed number as it is.
const bool kPhoneOnLogin = kRealOtp || kOtpApiBase != '';

abstract class OtpService {
  /// [phoneE164] looks like "+919876543210".
  Future<void> sendOtp(String phoneE164);

  /// true = code correct, false = wrong code.
  /// Throw [OtpRateLimitException] when too many attempts were made.
  Future<bool> verifyOtp(String phoneE164, String code);

  /// DEBUG ONLY: a code the OTP screen types in by itself to simulate SMS
  /// auto-fill. Return null (real services) to switch the simulation off.
  String? get debugAutofillCode;

  /// Said under the code boxes when no SMS is on its way (test versions).
  String? get testNote;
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
