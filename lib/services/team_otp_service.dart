import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:powerbunkhost/services/otp_service.dart';

/// Phone login through the team's server.
///
/// The server sends the code and checks it, then answers with a Firebase
/// login token. While it has no SMS service it uses a fixed test code; adding
/// the real one is a change on the server, the app stays the same.
class TeamOtpService implements OtpService {
  TeamOtpService({
    String baseUrl = kOtpApiBase,
    this.realOnly = kRealOtp,
    http.Client? client,
    FirebaseAuth? auth,
  }) : _base = baseUrl.replaceFirst(RegExp(r'/+$'), ''),
       _http = client ?? http.Client(),
       _auth = auth ?? FirebaseAuth.instance;

  /// A Play Store build: refuse a server that still uses the test code.
  final bool realOnly;
  final String _base;
  final http.Client _http;
  final FirebaseAuth _auth;
  bool _testCode = false;

  @override
  Future<void> sendOtp(String phoneE164) async {
    final _Reply r;
    try {
      r = await _post('/auth/phone/start', {'phone': phoneE164});
    } catch (e) {
      debugPrint('[otp] start: $e');
      throw const OtpSendException(
        "Couldn't reach Powerbunk. Check your connection and try again.",
      );
    }
    if (!r.ok) {
      debugPrint('[otp] start: ${r.status} ${r.code}');
      throw switch (r.status) {
        400 => const OtpSendException(
          "That number doesn't look right. Please check it.",
        ),
        403 => const OtpSendException(
          "This number can't be used on the test server.",
        ),
        429 => const OtpRateLimitException(),
        503 => const OtpSendException(
          "We can't send codes right now. Please try again later.",
        ),
        _ => const OtpSendException(),
      };
    }
    // Not told = not sure, and then a store build must not go on.
    if (realOnly && r.record['dummy'] != false) {
      debugPrint('[otp] the server uses a test code');
      throw const OtpSendException(
        "Phone sign-in isn't ready yet. Please try again later.",
      );
    }
    _testCode = r.record['dummy'] == true;
  }

  @override
  Future<bool> verifyOtp(String phoneE164, String code) async {
    final _Reply r;
    try {
      // With the guest's own login the server adds the number to it, so what
      // the guest saved stays. A number with an account opens that account.
      final String? login = await _auth.currentUser?.getIdToken();
      r = await _post('/auth/phone/verify', {
        'phone': phoneE164,
        'code': code,
      }, login);
    } catch (e) {
      debugPrint('[otp] verify: $e');
      throw const OtpVerifyException(
        "Couldn't reach Powerbunk. Check your connection and try again.",
      );
    }
    final Object? token = r.record['customToken'];
    if (r.ok && token is String) {
      try {
        await _auth.signInWithCustomToken(token);
      } catch (e) {
        debugPrint('[otp] sign-in: $e');
        throw const OtpVerifyException(
          "Couldn't sign you in. Please ask for a new code and try again.",
        );
      }
      return true;
    }
    if (r.code == 'WRONG_CODE') return false;
    debugPrint('[otp] verify: ${r.status} ${r.code}');
    throw switch (r.status) {
      _ when r.code == 'CODE_EXPIRED' => const OtpVerifyException(
        'That code has expired. Tap resend for a new one.',
      ),
      403 => const OtpVerifyException(
        "This number can't sign in here. Please use another one.",
      ),
      409 => const OtpVerifyException(
        'This number belongs to another account. Log out first, then sign in '
        'with it.',
      ),
      429 => const OtpRateLimitException(),
      _ => const OtpVerifyException(),
    };
  }

  /// The app never knows the code, not even the test one.
  @override
  String? get debugAutofillCode => null;

  @override
  String? get testNote =>
      _testCode ? 'Test version: no SMS is sent. Use the test code.' : null;

  Future<_Reply> _post(
    String path,
    Map<String, String> body, [
    String? login,
  ]) async {
    final http.Response res = await _http
        .post(
          Uri.parse('$_base$path'),
          headers: {
            'accept': 'application/json',
            'content-type': 'application/json',
            if (login != null) 'authorization': 'Bearer $login',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 20));
    Object? out;
    try {
      out = jsonDecode(utf8.decode(res.bodyBytes));
    } on FormatException {
      // An HTML page from a proxy, or nothing at all.
    }
    return _Reply(res.statusCode, out is Map ? out : const {});
  }
}

class _Reply {
  const _Reply(this.status, this._body);

  final int status;
  final Map<dynamic, dynamic> _body;

  bool get ok => status >= 200 && status < 300 && _body['success'] == true;
  String get code => '${_body['code']}';
  Map<dynamic, dynamic> get record =>
      _body['record'] is Map ? _body['record'] as Map : const {};
}
