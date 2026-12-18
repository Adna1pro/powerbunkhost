import 'package:flutter/foundation.dart'
    show TargetPlatform, debugPrint, defaultTargetPlatform, kIsWeb;

/// Shared settings for Google web-service calls (Places, Routes, Geocoding).
/// The key and the app identity come from env.json (--dart-define-from-file).
class GoogleApi {
  static const String _androidKey = String.fromEnvironment('MAPS_API_KEY');

  /// iOS uses its own key, restricted to the iOS bundle ID. Falls back to
  /// the Android key if env.json has no MAPS_API_KEY_IOS.
  static const String _iosKey = String.fromEnvironment('MAPS_API_KEY_IOS');
  static const String _bundleId = String.fromEnvironment(
    'IOS_BUNDLE_ID',
    defaultValue: 'com.powerbunk.host.powerbunkhost',
  );

  static bool get _ios => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static String get key =>
      _ios && _iosKey.isNotEmpty ? _iosKey : _androidKey;
  static const String _pkg = String.fromEnvironment('ANDROID_PACKAGE');
  static const String _sha1 = String.fromEnvironment('ANDROID_SHA1');
  static const Duration timeout = Duration(seconds: 8);

  /// Google wants the certificate fingerprint as plain hex, no colons.
  static String get _cert => _sha1.replaceAll(RegExp(r'[^0-9a-fA-F]'), '');

  /// Headers that tell Google this call comes from the Android app that the
  /// key is restricted to.
  static Map<String, String> headers({String? fieldMask, bool json = false}) =>
      {
        if (json) 'Content-Type': 'application/json',
        'X-Goog-Api-Key': key,
        if (fieldMask != null) 'X-Goog-FieldMask': fieldMask,
        if (_ios) 'X-Ios-Bundle-Identifier': _bundleId,
        if (!_ios && _pkg.isNotEmpty) 'X-Android-Package': _pkg,
        if (!_ios && _cert.isNotEmpty) 'X-Android-Cert': _cert,
      };

  /// Prints WHY Google refused a call (see the `flutter run` console).
  static void log(String api, int status, String body) {
    debugPrint('[Google $api] HTTP $status: $body');
    debugPrint('[Google] key set: ${key.isNotEmpty}, '
        'package: "$_pkg", cert length: ${_cert.length} (should be 40)');
  }
}