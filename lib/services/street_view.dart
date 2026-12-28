import 'package:flutter/foundation.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:http/http.dart' as http;
import 'package:powerbunkhost/services/google_api.dart';

/// Street View opens in Google Maps through a normal web link, which is free
/// and needs no API key. (Showing it inside the app would be billed, and the
/// google_maps_flutter plugin has no Street View.)
class StreetView {
  const StreetView._();

  /// The link that opens the street photo closest to [p].
  static Uri link(LatLng p) => Uri.https('www.google.com', '/maps/@', {
    'api': '1',
    'map_action': 'pano',
    'viewpoint': _ll(p),
  });

  /// true only when Google clearly says there are no street photos near [p].
  ///
  /// This check is free, but it only answers once "Street View Static API" is
  /// enabled for our key. Until then, or offline, it returns false and the
  /// link opens as usual, so a key problem never blocks Street View.
  static Future<bool> hasNoPhotos(
    LatLng p, {
    http.Client? client,
    Duration timeout = const Duration(seconds: 2),
  }) async {
    final Uri uri = Uri.https(
      'maps.googleapis.com',
      '/maps/api/streetview/metadata',
      {'location': _ll(p), 'key': GoogleApi.key},
    );
    final http.Client c = client ?? http.Client();
    try {
      final http.Response r = await c
          .get(uri, headers: GoogleApi.headers())
          .timeout(timeout);
      return r.statusCode == 200 &&
          RegExp(r'"status"\s*:\s*"ZERO_RESULTS"').hasMatch(r.body);
    } catch (e) {
      // Only the type: the full error text can contain the link and its key.
      debugPrint('[street view] check skipped: ${e.runtimeType}');
      return false;
    } finally {
      if (client == null) c.close();
    }
  }

  static String _ll(LatLng p) => '${p.latitude},${p.longitude}';
}
