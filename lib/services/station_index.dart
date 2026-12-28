import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/services/api/api_client.dart';

/// All public stations, kept in memory. Source: the stations file on
/// Firebase Hosting. A copy is saved on the phone; the file is downloaded
/// again only when version.json shows a new version. No Firestore reads.
class StationIndex {
  static const String _base = kUseApi
      ? '$kApiBaseUrl/v1/stations'
      : 'https://powerbunk-7ba9e.web.app';
  static const Duration _checkEvery = Duration(hours: 1);

  List<Station> _all = const [];
  List<Station> _fileStations = const []; // from stations.v1.json
  // Added while the app runs: Open Charge Map areas and Powerbunk chargers.
  final Map<String, Station> _extra = {};
  int _version = 0;
  Future<void>? _initFuture;
  Timer? _timer;

  /// Goes up by one each time new data is loaded (the map can listen).
  final ValueNotifier<int> revision = ValueNotifier<int>(0);

  List<Station> get all => _all;
  /// The full stations file is in memory (not only a few extras).
  bool get hasFile => _fileStations.isNotEmpty;
  bool get isReady => _fileStations.isNotEmpty || _extra.isNotEmpty;

  /// Safe to call many times: the work runs once.
  Future<void> init() => _initFuture ??= _start();

  /// Tries the network again (used by the "Try again" button).
  Future<void> refresh() => _checkRemote();

  Future<void> _start() async {
    await _loadLocal();
    await _checkRemote();
    _timer = Timer.periodic(_checkEvery, (_) => _checkRemote());
  }

  void dispose() {
    _timer?.cancel();
    revision.dispose();
  }

  // ---------- disk ----------

  Future<File> _file() async {
    final Directory dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/stations.v1.json');
  }

  Future<void> _loadLocal() async {
    try {
      final File f = await _file();
      if (!await f.exists()) return;
      _apply(_parse(await f.readAsString()));
      debugPrint('[index] local: ${_all.length} stations, v$_version');
    } catch (e) {
      debugPrint('[index] local file unreadable: $e');
    }
  }

  // ---------- network ----------

  Future<void> _checkRemote() async {
    try {
      final http.Response v = await http
          .get(Uri.parse('$_base/version.json'))
          .timeout(const Duration(seconds: 10));
      if (v.statusCode != 200) throw 'version.json ${v.statusCode}';
      final int remote =
          ((jsonDecode(v.body) as Map<String, dynamic>)['version'] as num)
              .toInt();
      if (remote == _version && _all.isNotEmpty) {
        debugPrint('[index] up to date (v$_version)');
        return;
      }
      final http.Response r = await http
          .get(Uri.parse('$_base/stations.v1.json?v=$remote'))
          .timeout(const Duration(seconds: 30));
      if (r.statusCode != 200) throw 'stations file ${r.statusCode}';
      final String text = utf8.decode(r.bodyBytes);
      final _Parsed parsed = _parse(text); // throws if the file is bad
      final File f = await _file();
      final File tmp = File('${f.path}.tmp');
      await tmp.writeAsString(text, flush: true);
      await tmp.rename(f.path);
      _apply(parsed);
      debugPrint('[index] downloaded: ${_all.length} stations, v$_version');
    } catch (e) {
      // Offline or server problem: keep what we have.
      debugPrint('[index] check failed: $e');
    }
  }

  // ---------- parse ----------

  _Parsed _parse(String text) {
    final Map<String, dynamic> j = jsonDecode(text) as Map<String, dynamic>;
    final List<dynamic> fields = j['fields'] as List<dynamic>;
    final Map<String, int> ix = {
      for (int i = 0; i < fields.length; i++) fields[i].toString(): i,
    };
    final List<Station> out = [];
    for (final dynamic row in j['rows'] as List<dynamic>) {
      if (row is! List<dynamic>) continue;
      final Station? s = Station.fromRow(row, ix);
      if (s != null) out.add(s);
    }
    if (out.isEmpty) throw 'file has no stations';
    return _Parsed((j['version'] as num?)?.toInt() ?? 0, out);
  }

  void _apply(_Parsed p) {
    _fileStations = p.stations;
    _version = p.version;
    _merge();
  }

  /// File stations plus extras; an extra with the same id wins (it is
  /// newer, e.g. a live Open Charge Map row).
  void _merge() {
    final Set<String> extraIds = _extra.keys.toSet();
    _all = [
      for (final Station s in _fileStations)
        if (!extraIds.contains(s.id)) s,
      ..._extra.values,
    ];
    revision.value++;
  }

  /// Adds or refreshes stations fetched for an area (Open Charge Map).
  void addArea(List<Station> list) {
    if (list.isEmpty) return;
    for (final Station s in list) {
      _extra[s.id] = s;
    }
    _merge();
  }

  /// Replaces every Powerbunk charger with [list].
  void setPowerbunk(List<Station> list) {
    _extra.removeWhere((id, s) => s.isPowerbunk);
    for (final Station s in list) {
      _extra[s.id] = s;
    }
    _merge();
  }

  // ---------- queries ----------

  /// Stations inside the box.
  List<Station> inBounds({
    required double south,
    required double west,
    required double north,
    required double east,
  }) {
    return [
      for (final Station s in _all)
        if (s.lat >= south && s.lat <= north && s.lng >= west && s.lng <= east)
          s,
    ];
  }

  /// The [limit] stations nearest to the point, nearest first.
  /// Give south/west/north/east to look only inside the visible map.
  List<StationHit> nearest(
    double lat,
    double lng, {
    int limit = 50,
    double? south,
    double? west,
    double? north,
    double? east,
  }) {
    final bool boxed =
        south != null && west != null && north != null && east != null;
    final List<StationHit> hits = [];
    for (final Station s in _all) {
      if (boxed &&
          (s.lat < south || s.lat > north || s.lng < west || s.lng > east)) {
        continue;
      }
      hits.add(StationHit(s, _km(lat, lng, s.lat, s.lng)));
    }
    hits.sort((a, b) => a.km.compareTo(b.km));
    return hits.length <= limit ? hits : hits.sublist(0, limit);
  }

  /// Station by id (for Saved), or null when it is not in the file.
  Station? byId(String id) {
    for (final Station s in _all) {
      if (s.id == id) return s;
    }
    return null;
  }

  static double _km(double lat1, double lng1, double lat2, double lng2) {
    const double p = math.pi / 180;
    final double a =
        0.5 -
        math.cos((lat2 - lat1) * p) / 2 +
        math.cos(lat1 * p) *
            math.cos(lat2 * p) *
            (1 - math.cos((lng2 - lng1) * p)) /
            2;
    return 12742 * math.asin(math.sqrt(a));
  }
}

class _Parsed {
  const _Parsed(this.version, this.stations);
  final int version;
  final List<Station> stations;
}
