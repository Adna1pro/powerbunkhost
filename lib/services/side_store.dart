import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The two sides of the app: Host, and the map.
enum HomeTab { host, charge }

/// Remembers on this phone which side a person opens the app on. It belongs
/// to the account, so a new person (or a guest) always starts on the map.
class SideStore {
  const SideStore();

  static String _key(String uid) => 'home_side_$uid';

  Future<HomeTab> load(String? uid) async {
    if (uid == null) return HomeTab.charge;
    try {
      final SharedPreferences p = await SharedPreferences.getInstance();
      return p.getString(_key(uid)) == HomeTab.host.name
          ? HomeTab.host
          : HomeTab.charge;
    } catch (e) {
      debugPrint('Loading the side failed: $e');
      return HomeTab.charge;
    }
  }

  /// The account is gone: its choice goes with it.
  Future<void> clear(String uid) async {
    try {
      await (await SharedPreferences.getInstance()).remove(_key(uid));
    } catch (e) {
      debugPrint('Clearing the side failed: $e');
    }
  }

  Future<void> save(String? uid, HomeTab side) async {
    if (uid == null) return;
    try {
      final SharedPreferences p = await SharedPreferences.getInstance();
      await p.setString(_key(uid), side.name);
    } catch (e) {
      debugPrint('Saving the side failed: $e');
    }
  }
}
