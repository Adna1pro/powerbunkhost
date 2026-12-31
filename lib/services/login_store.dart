import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:powerbunkhost/services/otp_service.dart';
import 'package:powerbunkhost/services/user_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Signing in with a phone number is compulsory: this says who still has to.
class LoginStore {
  const LoginStore({this.phoneOnLogin = kPhoneOnLogin});

  /// true = the number has to be on the Firebase login. false = the demo,
  /// which leaves the guest login as it is, so the profile's number counts.
  final bool phoneOnLogin;

  static const String _key = 'login_page_v1';

  Future<bool> needsNumber(User user, UserRepository users) async {
    if ((user.phoneNumber ?? '').isNotEmpty) return false;
    if (phoneOnLogin) return true;
    if (await _read() == user.uid) return false; // works offline too
    try {
      final String? phone =
          (await users.getUser(user.uid).timeout(const Duration(seconds: 8)))
              ?.phone;
      return (phone ?? '').trim().isEmpty;
    } catch (e) {
      debugPrint('Phone check failed: $e');
      return true;
    }
  }

  /// Signed in on this phone.
  Future<void> signedIn(String uid) async {
    try {
      await (await SharedPreferences.getInstance()).setString(_key, uid);
    } catch (e) {
      debugPrint('Saving the login failed: $e');
    }
  }

  Future<String?> _read() async {
    try {
      return (await SharedPreferences.getInstance()).getString(_key);
    } catch (e) {
      debugPrint('Loading the login failed: $e');
      return null;
    }
  }
}
