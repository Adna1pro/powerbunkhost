import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:http/http.dart' as http;
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/services/google_api.dart';

/// Google's own EV charging stations near a point (Places Text Search with
/// EV data). Adds stations missing from our data and, where Google knows
/// it, live availability ("2 of 4 free").
///
/// Cost: EV fields bill as "Text Search Enterprise + Atmosphere"; rating
/// and opening hours are in the same tier, so they add no cost. Each area
/// is fetched at most once per [_ttl]. Run with --dart-define=GOOGLE_EV=false
/// to switch it off.
class GoogleEvService {
  static const bool enabled = bool.fromEnvironment(
    'GOOGLE_EV',
    defaultValue: true,
  );
  static const Duration _ttl = Duration(minutes: 30);

  final Map<String, DateTime> _fetched = {};

  static String _cell(LatLng p) =>
      '${(p.latitude * 20).round()}_${(p.longitude * 20).round()}';

  /// Null when switched off or this area was fetched recently.
  Future<List<Station>?> near(LatLng p, {double radiusM = 5000}) async {
    if (!enabled || GoogleApi.key.isEmpty) return null;
    final String cell = _cell(p);
    final DateTime? at = _fetched[cell];
    if (at != null && DateTime.now().difference(at) < _ttl) return null;
    _fetched[cell] = DateTime.now();
    try {
      final http.Response res = await http
          .post(
            Uri.parse('https://places.googleapis.com/v1/places:searchText'),
            headers: GoogleApi.headers(
              json: true,
              fieldMask:
                  'places.id,places.displayName,'
                  'places.formattedAddress,places.location,'
                  'places.evChargeOptions,places.rating,'
                  'places.userRatingCount,places.currentOpeningHours',
            ),
            body: jsonEncode({
              'textQuery': 'EV charging station',
              'includedType': 'electric_vehicle_charging_station',
              'strictTypeFiltering': true,
              'regionCode': 'in',
              'pageSize': 20,
              'locationBias': {
                'circle': {
                  'center': {'latitude': p.latitude, 'longitude': p.longitude},
                  'radius': radiusM,
                },
              },
            }),
          )
          .timeout(GoogleApi.timeout);
      if (res.statusCode != 200) {
        GoogleApi.log('EV Text Search', res.statusCode, res.body);
        return null;
      }
      return parse(res.body);
    } catch (e) {
      debugPrint('[google-ev] $e');
      return null;
    }
  }

  static const Map<String, String> _plug = {
    'EV_CONNECTOR_TYPE_CCS_COMBO_2': 'CCS2',
    'EV_CONNECTOR_TYPE_CCS_COMBO_1': 'CCS1',
    'EV_CONNECTOR_TYPE_TYPE_2': 'Type 2',
    'EV_CONNECTOR_TYPE_CHADEMO': 'CHAdeMO',
    'EV_CONNECTOR_TYPE_J1772': 'Type 1',
    'EV_CONNECTOR_TYPE_TESLA': 'Tesla',
    'EV_CONNECTOR_TYPE_NACS': 'Tesla',
    'EV_CONNECTOR_TYPE_UNSPECIFIED_GB_T': 'GB/T',
    'EV_CONNECTOR_TYPE_UNSPECIFIED_WALL_OUTLET': '3-pin',
  };

  /// Places JSON → stations (id "g_<placeId>"). Public for tests.
  static List<Station> parse(String body) {
    final Object? j = jsonDecode(body);
    if (j is! Map) return const [];
    final List<Station> out = [];
    for (final Object? p in (j['places'] as List?) ?? const []) {
      if (p is! Map) continue;
      final Map? loc = p['location'] as Map?;
      if (loc == null) continue;
      final Map ev = (p['evChargeOptions'] as Map?) ?? const {};
      final Set<String> plugs = {};
      double kw = 0;
      int count = 0, free = 0, known = 0;
      bool live = false;
      for (final Object? a
          in (ev['connectorAggregation'] as List?) ?? const []) {
        if (a is! Map) continue;
        final String? name = _plug[a['type']];
        if (name != null) plugs.add(name);
        final double k = (a['maxChargeRateKw'] as num?)?.toDouble() ?? 0;
        if (k > kw) kw = k;
        final int c = (a['count'] as num?)?.toInt() ?? 0;
        count += c;
        if (a['availableCount'] is num) {
          live = true;
          free += (a['availableCount'] as num).toInt();
          known += c;
        }
      }
      out.add(
        Station(
          id: 'g_${p['id']}',
          name:
              ((p['displayName'] as Map?)?['text'] as String?) ??
              'Charging station',
          address: (p['formattedAddress'] as String?) ?? '',
          lat: (loc['latitude'] as num).toDouble(),
          lng: (loc['longitude'] as num).toDouble(),
          connectors: plugs.toList(),
          ports: (ev['connectorCount'] as num?)?.toInt() ?? count,
          kwPerPort: const [],
          kwMax: kw > 0 ? kw : null,
          operator: null,
          source: 'google',
          otherNames: const [],
          freeNow: live ? free : null,
          freeOf: live ? known : null,
          rating: (p['rating'] as num?)?.toDouble(),
          ratingCount: (p['userRatingCount'] as num?)?.toInt(),
          openNow: (p['currentOpeningHours'] as Map?)?['openNow'] as bool?,
        ),
      );
    }
    return out;
  }
}
