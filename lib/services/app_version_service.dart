import 'package:package_info_plus/package_info_plus.dart';
import 'package:powerbunkhost/services/firestore_db.dart';

/// app_config/app_version { minBuildAndroid: 12 } in Firestore. Older builds
/// must update: raise it before a change they can't handle, such as the
/// database move. No document = every build may run.
///
/// Always read from Firestore, whatever database the rest of the app uses:
/// an old build must still find it after the move.
class AppVersionService {
  /// [build] is the number after "+" in pubspec.yaml's version.
  static bool isTooOld(int build, Map<String, dynamic>? config) {
    final Object? min = config?['minBuildAndroid'];
    return min is num && build < min;
  }

  Stream<bool> watchTooOld() async* {
    final PackageInfo info = await PackageInfo.fromPlatform();
    final int? build = int.tryParse(info.buildNumber);
    if (build == null) return;
    yield* powerbunkDb()
        .collection('app_config')
        .doc('app_version')
        .snapshots()
        .map((d) => isTooOld(build, d.data()));
  }
}
