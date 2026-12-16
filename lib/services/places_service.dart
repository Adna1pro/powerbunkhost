import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart' show debugPrint;

import 'package:google_maps_flutter/google_maps_flutter.dart'
    show LatLng, LatLngBounds;
import 'package:http/http.dart' as http;
import 'package:powerbunkhost/services/google_api.dart';

class PlaceSuggestion {
  const PlaceSuggestion(this.placeId, this.primary, this.secondary);
  final String placeId;
  final String primary;
  final String secondary;
}

/// A place Google understood: name, address, where, and how big it is.
class PlaceResult {
  const PlaceResult({
    required this.name,
    required this.address,
    required this.pos,
    this.id = '',
    this.viewport,
    this.types = const [],
  });

  final String id;
  final String name;
  final String address;
  final LatLng pos;

  /// The area the place covers (a neighbourhood is km wide, a shop metres).
  final LatLngBounds? viewport;
  final List<String> types;

  /// A neighbourhood, town or city (not a single building or street).
  bool get isArea => types.any(
    const {
      'locality',
      'sublocality',
      'sublocality_level_1',
      'sublocality_level_2',
      'neighborhood',
      'administrative_area_level_1',
      'administrative_area_level_2',
      'administrative_area_level_3',
      'political',
      'postal_code',
    }.contains,
  );

  static PlaceResult? fromPlace(Map p) {
    final Map? loc = p['location'] as Map?;
    if (loc == null) return null;
    LatLngBounds? vp;
    final Map? v = p['viewport'] as Map?;
    if (v != null && v['low'] is Map && v['high'] is Map) {
      LatLng pt(Map m) => LatLng(
        (m['latitude'] as num).toDouble(),
        (m['longitude'] as num).toDouble(),
      );
      vp = LatLngBounds(
        southwest: pt(v['low'] as Map),
        northeast: pt(v['high'] as Map),
      );
    }
    return PlaceResult(
      id: (p['id'] as String?) ?? '',
      name: ((p['displayName'] as Map?)?['text'] as String?) ?? '',
      address: (p['formattedAddress'] as String?) ?? '',
      pos: LatLng(
        (loc['latitude'] as num).toDouble(),
        (loc['longitude'] as num).toDouble(),
      ),
      viewport: vp,
      types: [
        for (final Object? t in (p['types'] as List?) ?? const [])
          if (t is String) t,
      ],
    );
  }
}

class PlaceAddress {
  const PlaceAddress(this.title, this.subtitle);
  final String title;
  final String subtitle;
}

/// Google Places (New) + Geocoding over REST.
/// Later this can be swapped for calls to your own backend.
class PlacesService {
  static const Duration _timeout = GoogleApi.timeout;

  /// One token per search session (typing + the final pick) keeps billing per session.
  String newSession() {
    final r = Random.secure();
    return List.generate(32, (_) => r.nextInt(16).toRadixString(16)).join();
  }

  Future<List<PlaceSuggestion>> autocomplete(
    String input, {
    required String session,
    LatLng? near,
  }) async {
    final res = await http
        .post(
          Uri.parse('https://places.googleapis.com/v1/places:autocomplete'),
          headers: GoogleApi.headers(
            json: true,
            fieldMask:
                'suggestions.placePrediction.placeId,'
                'suggestions.placePrediction.structuredFormat',
          ),
          body: jsonEncode({
            'input': input,
            'sessionToken': session,
            'includedRegionCodes': ['in'],
            if (near != null)
              'locationBias': {
                'circle': {
                  'center': {
                    'latitude': near.latitude,
                    'longitude': near.longitude,
                  },
                  'radius': 30000.0,
                },
              },
          }),
        )
        .timeout(_timeout);
    if (res.statusCode != 200) {
      GoogleApi.log('Autocomplete', res.statusCode, res.body);
      throw Exception('Autocomplete ${res.statusCode}');
    }
    final List list = (jsonDecode(res.body)['suggestions'] as List?) ?? [];
    return list
        .map((e) => e['placePrediction'])
        .where((p) => p != null)
        .map<PlaceSuggestion>(
          (p) => PlaceSuggestion(
            p['placeId'] as String,
            (p['structuredFormat']?['mainText']?['text'] ?? '') as String,
            (p['structuredFormat']?['secondaryText']?['text'] ?? '') as String,
          ),
        )
        .toList();
  }

  static const String _placeFields =
      'id,displayName,formattedAddress,location,viewport,types';

  /// Full details of a suggestion the driver picked.
  Future<PlaceResult> place(String placeId, String session) async {
    final res = await http
        .get(
          Uri.https('places.googleapis.com', '/v1/places/$placeId', {
            'sessionToken': session,
          }),
          headers: GoogleApi.headers(fieldMask: _placeFields),
        )
        .timeout(_timeout);
    if (res.statusCode != 200) {
      GoogleApi.log('Place Details', res.statusCode, res.body);
      throw Exception('Place ${res.statusCode}');
    }
    final PlaceResult? r = PlaceResult.fromPlace(jsonDecode(res.body) as Map);
    if (r == null) throw Exception('Place has no location');
    return r;
  }

  /// Google Text Search: understands names like "IIT", "Phoenix mall",
  /// "airport" in context. Results near [near] come first.
  Future<List<PlaceResult>> textSearch(
    String query, {
    LatLng? near,
    int max = 5,
  }) async {
    final res = await http
        .post(
          Uri.parse('https://places.googleapis.com/v1/places:searchText'),
          headers: GoogleApi.headers(
            json: true,
            fieldMask: _placeFields
                .split(',')
                .map((f) => 'places.$f')
                .join(','),
          ),
          body: jsonEncode({
            'textQuery': query,
            'regionCode': 'in',
            'languageCode': 'en',
            'pageSize': max,
            if (near != null)
              'locationBias': {
                'circle': {
                  'center': {
                    'latitude': near.latitude,
                    'longitude': near.longitude,
                  },
                  'radius': 50000.0,
                },
              },
          }),
        )
        .timeout(_timeout);
    if (res.statusCode != 200) {
      GoogleApi.log('Text Search', res.statusCode, res.body);
      throw Exception('Text Search ${res.statusCode}');
    }
    return [
      for (final Object? p in (jsonDecode(res.body)['places'] as List?) ?? [])
        if (p is Map)
          if (PlaceResult.fromPlace(p) case final PlaceResult r) r,
    ];
  }

  /// Geocoding fallback for an address or area name, in India.
  Future<PlaceResult?> geocode(String query) async {
    final res = await http
        .get(
          Uri.https('maps.googleapis.com', '/maps/api/geocode/json', {
            'address': query,
            'components': 'country:IN',
            'language': 'en',
            'key': GoogleApi.key,
          }),
          headers: GoogleApi.headers(),
        )
        .timeout(_timeout);
    final Map body = jsonDecode(res.body) as Map;
    if (res.statusCode != 200 || body['status'] != 'OK') return null;
    final Map r = (body['results'] as List).first as Map;
    final Map g = r['geometry'] as Map;
    final Map l = g['location'] as Map;
    LatLngBounds? vp;
    final Map? v = g['viewport'] as Map?;
    if (v != null) {
      LatLng pt(Map m) =>
          LatLng((m['lat'] as num).toDouble(), (m['lng'] as num).toDouble());
      vp = LatLngBounds(
        southwest: pt(v['southwest'] as Map),
        northeast: pt(v['northeast'] as Map),
      );
    }
    final String addr = (r['formatted_address'] as String?) ?? query;
    return PlaceResult(
      id: (r['place_id'] as String?) ?? '',
      name: addr.split(',').first,
      address: addr,
      pos: LatLng((l['lat'] as num).toDouble(), (l['lng'] as num).toDouble()),
      viewport: vp,
      types: [
        for (final Object? t in (r['types'] as List?) ?? const [])
          if (t is String) t,
      ],
    );
  }

  /// Best guess for what the driver meant: Text Search, then Geocoding.
  Future<PlaceResult?> resolve(String query, {LatLng? near}) async {
    try {
      final List<PlaceResult> r = await textSearch(query, near: near, max: 1);
      if (r.isNotEmpty) return r.first;
    } catch (e) {
      debugPrint('[places] text search failed: $e');
    }
    try {
      return await geocode(query);
    } catch (e) {
      debugPrint('[places] geocode failed: $e');
      return null;
    }
  }

  Future<LatLng> placeLatLng(String placeId, String session) async {
    final res = await http
        .get(
          Uri.https('places.googleapis.com', '/v1/places/$placeId', {
            'sessionToken': session,
          }),
          headers: GoogleApi.headers(fieldMask: 'location'),
        )
        .timeout(_timeout);
    if (res.statusCode != 200) {
      GoogleApi.log('Place Details', res.statusCode, res.body);
      throw Exception('Place ${res.statusCode}');
    }
    final loc = jsonDecode(res.body)['location'] as Map;
    return LatLng(
      (loc['latitude'] as num).toDouble(),
      (loc['longitude'] as num).toDouble(),
    );
  }

  Future<PlaceAddress> reverseGeocode(LatLng p) async {
    final res = await http
        .get(
          Uri.https('maps.googleapis.com', '/maps/api/geocode/json', {
            'latlng': '${p.latitude},${p.longitude}',
            'language': 'en',
            'key': GoogleApi.key,
          }),
          headers: GoogleApi.headers(),
        )
        .timeout(_timeout);
    final body = jsonDecode(res.body) as Map;
    if (res.statusCode != 200 || body['status'] != 'OK') {
      GoogleApi.log('Geocoding', res.statusCode, res.body);
      throw Exception('Geocode ${body['status']}');
    }
    final List results = body['results'] as List;
    final Map r =
        results.firstWhere(
              (x) => !((x['types'] as List).contains('plus_code')),
              orElse: () => results.first,
            )
            as Map;
    final List<String> parts = [];
    for (final String s in (r['formatted_address'] as String).split(', ')) {
      // Skip "India" and a part that repeats the one before it. (H8)
      if (s == 'India' || (parts.isNotEmpty && parts.last == s)) continue;
      parts.add(s);
    }
    if (parts.length >= 4) {
      return PlaceAddress(parts.take(2).join(', '), parts.skip(2).join(', '));
    }
    if (parts.length >= 2) {
      return PlaceAddress(parts.first, parts.skip(1).join(', '));
    }
    return PlaceAddress(parts.join(', '), '');
  }

  /// Neighbourhood name for the charger's auto-name, e.g. "Besant Nagar".
  /// Returns '' if Google can't tell (the caller then uses a fallback).
  Future<String> localityOf(LatLng p) async {
    try {
      final res = await http
          .get(
            Uri.https('maps.googleapis.com', '/maps/api/geocode/json', {
              'latlng': '${p.latitude},${p.longitude}',
              'language': 'en',
              'key': GoogleApi.key,
            }),
            // This call had no app headers before: that was a bug.
            headers: GoogleApi.headers(),
          )
          .timeout(_timeout);
      final body = jsonDecode(res.body) as Map;
      if (res.statusCode != 200 || body['status'] != 'OK') {
        GoogleApi.log('Geocoding (locality)', res.statusCode, res.body);
        return '';
      }
      // Most specific first.
      const wanted = [
        'sublocality_level_1',
        'sublocality',
        'neighborhood',
        'locality',
      ];
      final List results = body['results'] as List;
      for (final type in wanted) {
        for (final r in results) {
          for (final c in (r['address_components'] as List)) {
            if ((c['types'] as List).contains(type)) {
              return c['long_name'] as String;
            }
          }
        }
      }
    } catch (e) {
      debugPrint('localityOf failed: $e');
    }
    return '';
  }
}
