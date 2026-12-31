import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:powerbunkhost/services/auth_service.dart';
import 'package:powerbunkhost/services/charger_repository.dart';
import 'package:powerbunkhost/services/side_store.dart';
import 'package:powerbunkhost/services/user_repository.dart';

/// Log out and delete account.
///
/// OnboardingState already listens to FirebaseAuth: when the user becomes
/// null it resets the app to the map. That news comes a moment later, so the
/// screen goes to the map itself before it closes the Profile page.
class AccountService {
  AccountService({
    required this._users,
    required this._chargers,
    FirebaseAuth? auth,
  })  : _auth = auth ?? FirebaseAuth.instance;

  final UserRepository _users;
  final ChargerRepository _chargers;
  final FirebaseAuth _auth;

  static const Duration _limit = Duration(seconds: 30);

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
  /// Throws [DeleteIncomplete] when it stopped while removing the data: some
  /// of it may be gone and the user is still signed in. Tapping again removes
  /// the rest. Throws anything else when nothing was deleted.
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

    try {
      // Without a connection Firestore waits instead of failing.
      await _chargers.deleteAllChargers(uid).timeout(_limit);
      await _users.deleteUserData(uid).timeout(_limit);
    } catch (e) {
      debugPrint('Deleting the data stopped: $e');
      throw const DeleteIncomplete();
    }
    await const SideStore().clear(uid);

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

/// The data was only partly deleted, or maybe not at all.
class DeleteIncomplete implements Exception {
  const DeleteIncomplete();
}

enum DeleteResult { done, cancelled, loginKept }
