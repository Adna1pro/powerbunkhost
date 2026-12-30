import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/services/google_api.dart';
import 'package:powerbunkhost/services/station_match.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One Google photo of a station. The picture itself is asked for only when
/// it is about to be seen ([StationPhotoService.imageUrl]).
class StationPhoto {
  const StationPhoto({required this.name, this.author, this.authorUrl});

  /// "places/…/photos/…". It expires, so it is never saved.
  final String name;

  /// Who took it. Google requires the credit next to the photo.
  final String? author;
  final String? authorUrl;
}

/// Google said no, or there is no connection. Unlike "no photo", worth
/// another try.
class StationPhotoException implements Exception {
  const StationPhotoException(this.message);

  final String message;

  @override
  String toString() => 'StationPhotoException: $message';
}

/// Real photos of a public charging station, from Google Places.
///
/// Cost (India prices, 30 Dec 2026), only when a station's details open:
///  - finding the place: Text Search Pro, 35,000 a month free, then $9.60
///    per 1,000. Once per station and phone: the Place ID is kept;
///  - its list of photos: free (Place Details Essentials, IDs only);
///  - each picture looked at: Place Details Photos, 7,000 a month free, then
///    $2.10 per 1,000.
/// Run with --dart-define=STATION_PHOTOS=false to switch it off.
///
/// Google's terms: only the Place ID may be stored. Photo names and links
/// stay in memory for [_ttl].
class StationPhotoService {
  /// The arguments are for tests.
  StationPhotoService({
    http.Client? client,
    DateTime Function()? now,
    bool? hasKey,
  }) : _http = client ?? http.Client(),
       _now = now ?? DateTime.now,
       _hasKey = hasKey ?? GoogleApi.key.isNotEmpty;

  static const bool enabled = bool.fromEnvironment(
    'STATION_PHOTOS',
    defaultValue: true,
  );

  /// Google has up to 10; each one swiped to is paid for.
  static const int maxPhotos = 5;

  static const Duration _ttl = Duration(minutes: 30);
  static const String _prefsKey = 'station_place_ids_v1';
  static const int _maxSaved = 1000;

  /// Places change: a match is checked again after half a year, and a
  /// station Google didn't know after a month.
  static const int _matchDays = 180;
  static const int _noMatchDays = 30;

  final http.Client _http;
  final DateTime Function() _now;
  final bool _hasKey;
  final Map<String, ({DateTime at, Future<List<StationPhoto>> photos})> _lists =
      {};
  final Map<String, ({DateTime at, Future<String> url})> _urls = {};

  /// The photos of [s], best first. Empty when Google has none, or none that
  /// surely belong to this station. Throws when they couldn't be loaded.
  Future<List<StationPhoto>> photosOf(Station s) {
    // A host's charger is at their home: Google's photos there are not of it.
    if (!enabled || s.isPowerbunk) return Future.value(const []);
    final cached = _lists[s.id];
    if (cached != null && _fresh(cached.at)) return cached.photos;
    final Future<List<StationPhoto>> f = _load(s);
    _lists[s.id] = (at: _now(), photos: f);
    // A failure is not remembered.
    f.then<void>((_) {}, onError: (_) => _lists.remove(s.id));
    return f;
  }

  /// A link to the picture that works without our key.
  Future<String> imageUrl(StationPhoto p) {
    final cached = _urls[p.name];
    if (cached != null && _fresh(cached.at)) return cached.url;
    final Future<String> f = _media(p);
    _urls[p.name] = (at: _now(), url: f);
    f.then<void>((_) {}, onError: (_) => _urls.remove(p.name));
    return f;
  }

  /// The link stopped working: ask for a new one next time.
  void forget(StationPhoto p) => _urls.remove(p.name);

  bool _fresh(DateTime at) => _now().difference(at) < _ttl;

  Future<List<StationPhoto>> _load(Station s) async {
    if (!_hasKey) {
      throw const StationPhotoException('no Google key in this build');
    }
    if (s.isGoogle && s.id.startsWith('g_')) {
      return await _details(s.id.substring(2)) ?? const [];
    }
    final String? saved = await _savedPlace(s.id);
    if (saved == '') return const [];
    if (saved != null) {
      final List<StationPhoto>? photos = await _details(saved);
      if (photos != null) return photos;
      // Google dropped that place: look for the station again.
    }
    return _search(s);
  }

  Future<List<StationPhoto>> _search(Station s) async {
    // 200 m around the station (a degree of latitude is 111 km; one of
    // longitude is never much shorter in India).
    const double d = 0.002;
    final Map<String, dynamic> j = await _send(
      'Text Search',
      () => _http.post(
        Uri.parse('https://places.googleapis.com/v1/places:searchText'),
        headers: GoogleApi.headers(
          json: true,
          fieldMask:
              'places.id,places.displayName,places.location,places.photos',
        ),
        body: jsonEncode({
          'textQuery': 'EV charging station',
          'includedType': 'electric_vehicle_charging_station',
          'strictTypeFiltering': true,
          'pageSize': 20,
          'locationRestriction': {
            'rectangle': {
              'low': {'latitude': s.lat - d, 'longitude': s.lng - d},
              'high': {'latitude': s.lat + d, 'longitude': s.lng + d},
            },
          },
        }),
      ),
    );
    final Map<String, Map> byId = {};
    final List<PlaceCandidate> places = [];
    for (final Object? p in (j['places'] as List?) ?? const []) {
      if (p is! Map) continue;
      final Object? id = p['id'];
      final Object? loc = p['location'];
      final Object? name = p['displayName'];
      if (id is! String || loc is! Map || name is! Map) continue;
      byId[id] = p;
      places.add(
        PlaceCandidate(
          id: id,
          name: (name['text'] as String?) ?? '',
          lat: (loc['latitude'] as num).toDouble(),
          lng: (loc['longitude'] as num).toDouble(),
        ),
      );
    }
    final PlaceCandidate? match = matchPlace(s, places);
    debugPrint(
      '[station-photos] "${s.name}" (${s.operator}) is '
      '${match == null ? 'none of' : '"${match.name}" out of'} '
      '${[for (final PlaceCandidate p in places) p.name]}',
    );
    await _savePlace(s.id, match?.id ?? '');
    return match == null ? const [] : _photosIn(byId[match.id]!);
  }

  /// Null when the place no longer exists.
  Future<List<StationPhoto>?> _details(String placeId) async {
    final Map<String, dynamic> j = await _send(
      'Place Details',
      () => _http.get(
        Uri.https('places.googleapis.com', '/v1/places/$placeId'),
        headers: GoogleApi.headers(fieldMask: 'id,photos'),
      ),
      gone: true,
    );
    return j.isEmpty ? null : _photosIn(j);
  }

  Future<String> _media(StationPhoto p) async {
    // The key goes in a header, so it is not part of any link.
    final Map<String, dynamic> j = await _send(
      'Place Photo',
      () => _http.get(
        Uri.https('places.googleapis.com', '/v1/${p.name}/media', {
          'maxWidthPx': '1080',
          'skipHttpRedirect': 'true',
        }),
        headers: GoogleApi.headers(),
      ),
    );
    final Object? url = j['photoUri'];
    if (url is! String) throw const StationPhotoException('no photo link');
    return url;
  }

  /// The answer as JSON. With [gone], a place that no longer exists gives {}.
  Future<Map<String, dynamic>> _send(
    String api,
    Future<http.Response> Function() call, {
    bool gone = false,
  }) async {
    final http.Response res = await call().timeout(GoogleApi.timeout);
    if (gone && res.statusCode == 404) return const {};
    if (res.statusCode != 200) {
      GoogleApi.log(api, res.statusCode, res.body);
      throw StationPhotoException('$api: HTTP ${res.statusCode}');
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  static List<StationPhoto> _photosIn(Map place) => [
    for (final Object? p in (place['photos'] as List?) ?? const [])
      if (p is Map && p['name'] is String) _photo(p),
  ].take(maxPhotos).toList();

  static StationPhoto _photo(Map p) {
    final Object? by = (p['authorAttributions'] as List?)?.firstOrNull;
    final Map a = by is Map ? by : const {};
    final String? uri = a['uri'] as String?;
    return StationPhoto(
      name: p['name'] as String,
      author: a['displayName'] as String?,
      authorUrl: uri != null && uri.startsWith('//') ? 'https:$uri' : uri,
    );
  }

  // ---------- Place IDs kept on the phone ----------

  int get _today => _now().millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;

  /// The Place ID of a station, '' = Google doesn't have it, null = not
  /// looked up yet, or too long ago.
  Future<String?> _savedPlace(String stationId) async {
    final Object? e = (await _saved())[stationId];
    if (e is! List || e.length != 2) return null;
    final String id = e[0] as String;
    final int age = _today - (e[1] as int);
    return age < (id.isEmpty ? _noMatchDays : _matchDays) ? id : null;
  }

  Future<void> _savePlace(String stationId, String placeId) async {
    final Map<String, dynamic> all = await _saved()
      ..remove(stationId)
      ..[stationId] = [placeId, _today];
    while (all.length > _maxSaved) {
      all.remove(all.keys.first); // the oldest
    }
    try {
      await (await SharedPreferences.getInstance()).setString(
        _prefsKey,
        jsonEncode(all),
      );
    } catch (e) {
      debugPrint('[station-photos] $e');
    }
  }

  Future<Map<String, dynamic>> _saved() async {
    try {
      final String? s = (await SharedPreferences.getInstance()).getString(
        _prefsKey,
      );
      if (s != null) return jsonDecode(s) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('[station-photos] $e');
    }
    return {};
  }
}
