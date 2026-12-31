import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The login page after the splash has "Skip for now": the map, search and
/// routes are open to everybody. false = signing in is compulsory.
const bool kCanSkipLogin = true;

/// Remembers on this phone whether the login page after the splash is done.
class LoginStore {
  const LoginStore();

  static const String _key = 'login_page_v1';
  static const String _skipped = 'skipped';

  /// Asked once, when the app starts. A real login never sees the page.
  Future<bool> shouldAsk(User user) async {
    if (!user.isAnonymous) return false;
    final String? done = await _read();
    if (kCanSkipLogin && done == _skipped) return false;
    // The demo code leaves the guest login as it is, so its uid is kept.
    return done != user.uid;
  }

  Future<void> skipped() => _write(_skipped);

  /// Signed in. After a log out the next start asks again.
  Future<void> signedIn(String uid) => _write(uid);

  Future<String?> _read() async {
    try {
      return (await SharedPreferences.getInstance()).getString(_key);
    } catch (e) {
      debugPrint('Loading the login choice failed: $e');
      return null;
    }
  }

  Future<void> _write(String v) async {
    try {
      await (await SharedPreferences.getInstance()).setString(_key, v);
    } catch (e) {
      debugPrint('Saving the login choice failed: $e');
    }
  }
}
