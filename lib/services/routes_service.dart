import 'dart:convert';

import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:http/http.dart' as http;
import 'package:powerbunkhost/services/google_api.dart';

/// "12 min", "1 h 5 min".
String fmtDuration(int seconds) {
  final int min = (seconds / 60).round();
  if (min < 1) return '1 min';
  if (min < 60) return '$min min';
  final int h = min ~/ 60;
  final int m = min % 60;
  return m == 0 ? '$h h' : '$h h $m min';
}

/// A driving route: the line to draw, plus distance and time.
/// [legSeconds] has one entry per leg (start → stop 1 → … → destination).
class RouteResult {
  const RouteResult(this.points, this.meters, this.seconds,
      [this.legSeconds = const []]);

  final List<LatLng> points;
  final int meters;
  final int seconds;
  final List<int> legSeconds;

  String get distanceLabel {
    if (meters < 1000) return '$meters m';
    final double km = meters / 1000;
    return km < 10 ? '${km.toStringAsFixed(1)} km' : '${km.round()} km';
  }

  String get durationLabel => fmtDuration(seconds);
}

/// Google Routes API (computeRoutes), driving only.
class RoutesService {
  /// [via] = up to 3 stops on the way, in order.
  Future<RouteResult> drive(LatLng from, LatLng to,
      {List<LatLng> via = const []}) async {
    Map<String, Object> place(LatLng p) => {
          'location': {
            'latLng': {'latitude': p.latitude, 'longitude': p.longitude},
          },
        };
    final res = await http
        .post(
      Uri.parse('https://routes.googleapis.com/directions/v2:computeRoutes'),
      headers: GoogleApi.headers(
        json: true,
        // Ask only for what we use: this keeps the call cheap.
        fieldMask: 'routes.duration,routes.distanceMeters,'
            'routes.polyline.encodedPolyline,routes.legs.duration',
      ),
      body: jsonEncode({
        'origin': {
          'location': {
            'latLng': {
              'latitude': from.latitude,
              'longitude': from.longitude,
            },
          },
        },
        'destination': place(to),
        if (via.isNotEmpty) 'intermediates': [for (final LatLng v in via) place(v)],
        'travelMode': 'DRIVE',
        // Live traffic, so drive times and arrival times are real.
        'routingPreference': 'TRAFFIC_AWARE',
        'languageCode': 'en-IN',
        'units': 'METRIC',
      }),
    )
        .timeout(const Duration(seconds: 12));

    if (res.statusCode != 200) {
      GoogleApi.log('Routes', res.statusCode, res.body);
      throw Exception('Routes ${res.statusCode}');
    }
    final List routes = (jsonDecode(res.body)['routes'] as List?) ?? [];
    if (routes.isEmpty) throw Exception('No route found');
    final Map r = routes.first as Map;

    // duration looks like "1234s"
    final String dur = (r['duration'] as String?) ?? '0s';
    final int seconds = int.tryParse(dur.replaceAll('s', '').split('.').first) ?? 0;
    final int meters = (r['distanceMeters'] as num?)?.toInt() ?? 0;
    final String encoded =
        (r['polyline']?['encodedPolyline'] as String?) ?? '';
    if (encoded.isEmpty) throw Exception('Route has no line');

    int secs(Object? d) =>
        int.tryParse(((d as String?) ?? '0s').replaceAll('s', '').split('.').first) ??
        0;
    final List<int> legs = [
      for (final Object? l in (r['legs'] as List?) ?? const [])
        if (l is Map) secs(l['duration']),
    ];
    return RouteResult(_decode(encoded), meters, seconds, legs);
  }

  /// Turns Google's compressed line text into map points.
  List<LatLng> _decode(String s) {
    final List<LatLng> out = [];
    int i = 0, lat = 0, lng = 0;
    while (i < s.length) {
      int shift = 0, result = 0, b;
      do {
        b = s.codeUnitAt(i++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      lat += (result & 1) != 0 ? ~(result >> 1) : (result >> 1);

      shift = 0;
      result = 0;
      do {
        b = s.codeUnitAt(i++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      lng += (result & 1) != 0 ? ~(result >> 1) : (result >> 1);

      out.add(LatLng(lat / 1e5, lng / 1e5));
    }
    return out;
  }
}