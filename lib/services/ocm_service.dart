import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:powerbunkhost/models/station.dart';

/// Live Open Charge Map lookups for areas the stations file does not
/// cover (e.g. a search for "Pondicherry"). The key comes from env.json
/// as OCM_API_KEY; without it nothing is fetched.
class OcmService {
  static const String _key = String.fromEnvironment('OCM_API_KEY');
  static const Duration _ttl = Duration(hours: 6);

  bool get enabled => _key.isNotEmpty;

  final Map<String, DateTime> _fetched = {};
  final Set<String> _inFlight = {};

  /// Cell of about 20 km: one fetch covers it for [_ttl].
  static String _cell(double lat, double lng) =>
      '${(lat * 5).round()}_${(lng * 5).round()}';

  /// Stations within [radiusKm] of the point, or null when this area was
  /// fetched recently (or is being fetched now).
  Future<List<Station>?> area(double lat, double lng, double radiusKm) async {
    if (!enabled) return null;
    final String cell = _cell(lat, lng);
    final DateTime? at = _fetched[cell];
    if (at != null && DateTime.now().difference(at) < _ttl) return null;
    if (!_inFlight.add(cell)) return null;
    try {
      final Uri uri = Uri.https('api.openchargemap.io', '/v3/poi/', {
        'output': 'json',
        'latitude': lat.toStringAsFixed(4),
        'longitude': lng.toStringAsFixed(4),
        'distance': math.min(math.max(radiusKm, 5), 40).toStringAsFixed(0),
        'distanceunit': 'KM',
        'maxresults': '300',
        'compact': 'false',
        'verbose': 'false',
        'key': _key,
      });
      final http.Response r = await http
          .get(uri)
          .timeout(const Duration(seconds: 15));
      if (r.statusCode != 200) {
        debugPrint('[ocm] HTTP ${r.statusCode}');
        return null;
      }
      final List<Station> out = parse(utf8.decode(r.bodyBytes));
      _fetched[cell] = DateTime.now();
      debugPrint('[ocm] $cell: ${out.length} stations');
      return out;
    } catch (e) {
      debugPrint('[ocm] failed: $e');
      return null;
    } finally {
      _inFlight.remove(cell);
    }
  }

  /// Open Charge Map JSON (compact=false) → stations. Public for tests.
  static List<Station> parse(String body) {
    final Object? j = jsonDecode(body);
    if (j is! List) return const [];
    final List<Station> out = [];
    for (final Object? row in j) {
      if (row is! Map) continue;
      final Map a = (row['AddressInfo'] as Map?) ?? const {};
      final double? lat = (a['Latitude'] as num?)?.toDouble();
      final double? lng = (a['Longitude'] as num?)?.toDouble();
      final Object? id = row['ID'];
      if (lat == null || lng == null || id == null) continue;

      final Set<String> plugs = {};
      final List<double> kws = [];
      int ports = 0;
      for (final Object? c in (row['Connections'] as List?) ?? const []) {
        if (c is! Map) continue;
        final String? p = plugName(
          ((c['ConnectionType'] as Map?)?['Title'] as String?) ?? '',
        );
        if (p != null) plugs.add(p);
        final double? kw = (c['PowerKW'] as num?)?.toDouble();
        if (kw != null && kw > 0) kws.add(kw);
        ports += (c['Quantity'] as num?)?.toInt() ?? 1;
      }
      final int points = (row['NumberOfPoints'] as num?)?.toInt() ?? 0;
      final String op =
          (((row['OperatorInfo'] as Map?)?['Title'] as String?) ?? '').trim();
      final String name = ((a['Title'] as String?) ?? '').trim();
      out.add(
        Station(
          id: 'ocm_$id',
          name: name.isEmpty ? 'Charging station' : name,
          address: [a['AddressLine1'], a['Town'], a['StateOrProvince']]
              .whereType<String>()
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .join(', '),
          lat: lat,
          lng: lng,
          connectors: plugs.toList(),
          ports: points > 0 ? points : ports,
          kwPerPort: kws,
          kwMax: kws.isEmpty ? null : kws.reduce(math.max),
          operator: op.isEmpty || op.toLowerCase().contains('unknown')
              ? null
              : op,
          source: 'ocm',
          otherNames: const [],
          access: accessOf(
            ((row['UsageType'] as Map?)?['Title'] as String?) ?? '',
          ),
        ),
      );
    }
    return out;
  }

  /// Open Charge Map usage type → 'public', 'restricted', 'private'.
  /// "Public - Membership Required" counts as restricted.
  static String? accessOf(String title) {
    final String t = title.toLowerCase();
    if (t.isEmpty || t.contains('unknown')) return null;
    if (t.contains('private') && !t.contains('visitors')) return 'private';
    if (t.contains('membership') ||
        t.contains('notice') ||
        t.contains('restricted') ||
        t.contains('visitors')) {
      return 'restricted';
    }
    if (t.contains('public')) return 'public';
    return null;
  }

  /// Open Charge Map connection titles → the plug names the app uses.
  static String? plugName(String title) {
    final String t = title.toLowerCase();
    if (t.contains('ccs')) return t.contains('type 1') ? 'CCS1' : 'CCS2';
    if (t.contains('chademo')) return 'CHAdeMO';
    if (t.contains('gb-t') || t.contains('gb/t')) return 'GB/T';
    if (t.contains('tesla')) return 'Tesla';
    if (t.contains('type 2') || t.contains('mennekes')) return 'Type 2';
    if (t.contains('type 1') || t.contains('j1772')) return 'Type 1';
    if (t.contains('type d') ||
        t.contains('3 pin') ||
        t.contains('3-pin') ||
        t.contains('15a') ||
        t.contains('15 a') ||
        t.contains('domestic') ||
        t.contains('iec 60309')) {
      return '3-pin';
    }
    return null;
  }
}
