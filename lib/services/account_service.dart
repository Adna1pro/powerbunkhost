import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:powerbunkhost/services/auth_service.dart';
import 'package:powerbunkhost/services/charger_repository.dart';
import 'package:powerbunkhost/services/user_repository.dart';

/// Log out and delete account.
///
/// OnboardingState already listens to FirebaseAuth: when the user becomes
/// null it resets the app to the phone screen. So these methods only have to
/// sign out / delete; the screens just need to close the Profile page.
class AccountService {
  AccountService({
    required this._users,
    required this._chargers,
    FirebaseAuth? auth,
  })  : _auth = auth ?? FirebaseAuth.instance;

  final UserRepository _users;
  final ChargerRepository _chargers;
  final FirebaseAuth _auth;

  Future<void> logOut() => _auth.signOut();

  /// Removes all of the user's data, then the sign-in itself. (A5)
  ///
  /// 1. Google users confirm with Google first, so Firebase will accept the
  ///    final delete ("requires-recent-login"). Closing the chooser cancels
  ///    everything and nothing is deleted.
  /// 2. Data goes next (it needs the signed-in user to pass the rules):
  ///    chargers, notifications, saved, vehicles, logged charges, profile.
  /// 3. Then the sign-in itself.
  ///
  /// Returns [DeleteResult.done] when everything is gone,
  /// [DeleteResult.cancelled] when the user closed the Google chooser, and
  /// [DeleteResult.loginKept] when the data is gone but Firebase still
  /// refused to remove the sign-in (the user is signed out; the screen says
  /// so instead of claiming success).
  /// Throws if the data could not be deleted; the user can tap again.
  Future<DeleteResult> deleteAccount() async {
    final User? user = _auth.currentUser;
    if (user == null) return DeleteResult.done;
    final String uid = user.uid;

    final bool google = user.providerData.any(
      (p) => p.providerId == GoogleAuthProvider.PROVIDER_ID,
    );
    if (google) {
      final AuthCredential? cred = await AuthService.freshGoogleCredential();
      if (cred == null) return DeleteResult.cancelled;
      await user.reauthenticateWithCredential(cred);
    }

    await _chargers.deleteAllChargers(uid);
    await _users.deleteUserData(uid);

    try {
      await user.delete();
      return DeleteResult.done;
    } on FirebaseAuthException catch (e) {
      debugPrint('Deleting the sign-in failed (${e.code}); signing out.');
      await _auth.signOut();
      return DeleteResult.loginKept;
    }
  }
}

enum DeleteResult { done, cancelled, loginKept }
