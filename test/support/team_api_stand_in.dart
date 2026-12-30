import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:powerbunkhost/services/api/team_api_client.dart';

typedef Json = Map<String, dynamic>;

/// A small stand-in for the team's API, kept in memory. It follows the
/// written contract (number ids as text, versions, stages, pages of at most
/// two records), not their real server.
class TeamApiStandIn {
  final List<http.Request> seen = [];
  Json? host;
  final List<Json> properties = [];
  final List<Json> chargers = [];
  final List<Json> vehicles = [];
  final List<Json> requests = [];
  final List<Json> logs = [];
  final Map<String, Object> fixed = {}; // 'GET /path' -> answer
  final Set<String> loseAnswerOnce = {}; // done on the server, then a timeout
  String? conflictOn;
  int rejectTokens = 0;
  int tokenRenewals = 0;
  int _next = 1;

  late final TeamApiClient client = TeamApiClient(
    baseUrl: 'https://team.test/api/v1/',
    uid: () => 'me',
    token: ({bool fresh = false}) async {
      if (fresh) tokenRenewals++;
      return 'token-$tokenRenewals';
    },
    client: MockClient(_answer),
  );

  List<String> get calls => [
    for (final r in seen) '${r.method} ${r.url.path.substring(7)}',
  ];
  Json bodyOf(String call) =>
      jsonDecode(seen[calls.lastIndexOf(call)].body) as Json;

  static http.Response _json(int status, Object body) => http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    status,
    headers: {'content-type': 'application/json'},
  );
  static http.Response no(int status, String code) =>
      _json(status, {'success': false, 'code': code, 'message': code});
  static http.Response _ok(Json r) =>
      _json(200, {'success': true, 'record': r});

  http.Response _page(http.Request r, List<Json> all) {
    final int page = int.parse(r.url.queryParameters['page'] ?? '1');
    return _json(200, {
      'success': true,
      'records': all.skip((page - 1) * 2).take(2).toList(),
      'pagination': {
        'page': page,
        'limit': 2,
        'hasMore': all.length > page * 2,
      },
    });
  }

  Future<http.Response> _answer(http.Request r) async {
    seen.add(r);
    if (rejectTokens > 0) {
      rejectTokens--;
      return no(401, 'INVALID_TOKEN');
    }
    final String call = calls.last;
    final http.Response out = _route(r, call);
    if (loseAnswerOnce.remove(call)) throw http.ClientException('timeout');
    return out;
  }

  http.Response _add(List<Json> list, Json body, Json extra) {
    final Json? old = list
        .where((e) => e['clientRef'] == body['clientRef'])
        .firstOrNull;
    if (old != null) return _ok(old);
    final Json m = {
      ...body,
      'id': '${_next++}',
      'recordVersion': '1',
      ...extra,
    };
    list.add(m);
    return _json(201, {'success': true, 'record': m, 'created': true});
  }

  http.Response _route(http.Request r, String call) {
    if (call == conflictOn) return no(409, 'RECORD_CONFLICT');
    if (fixed[call] case final Object o) return _json(200, o);
    final Json body = r.body.isEmpty ? {} : jsonDecode(r.body) as Json;
    final List<String> p = r.url.pathSegments.skip(2).toList();
    switch (call) {
      case 'GET /me/host':
        return _json(200, {'success': true, 'host': host});
      case 'POST /me/host':
        host = {'id': '1', ...body};
        return _json(201, {'success': true, 'host': host});
      case 'GET /me/properties':
        return _json(200, {'success': true, 'records': properties});
      case 'POST /me/properties':
        return host == null
            ? no(409, 'HOST_REGISTRATION_REQUIRED')
            : _add(properties, body, {});
      case 'GET /me/chargers':
        return _page(r, chargers);
      case 'POST /me/chargers':
        final Json at = properties.firstWhere(
          (e) => e['id'] == body['propertyId'],
        );
        return _add(chargers, body, {
          'stage': 'p1Review',
          'online': false,
          for (final k in [
            'propertyType',
            'lat',
            'lng',
            'addressTitle',
            'addressSubtitle',
            'locality',
          ])
            k: at[k],
        });
      case 'GET /me/vehicles':
        return _json(200, {'success': true, 'records': vehicles});
      case 'POST /me/vehicles':
        return _add(vehicles, body, {'active': true});
      case 'GET /me/charging-requests':
        return _page(r, requests);
      case 'POST /me/charging-requests':
        return _add(requests, body, {'status': 'pending'});
      case 'GET /me/charge-logs':
        return _page(r, logs);
      case 'POST /me/charge-logs':
        return _add(logs, body, {});
    }
    if (p.length >= 3 && p[1] == 'properties' && r.method == 'PATCH') {
      return _ok(properties.firstWhere((e) => e['id'] == p[2])..addAll(body));
    }
    if (p.length >= 3 && (p[1] == 'chargers' || p[1] == 'charging-requests')) {
      final Json? m = (p[1] == 'chargers' ? chargers : requests)
          .where((e) => e['id'] == p[2])
          .firstOrNull;
      if (m == null) return no(404, 'RECORD_NOT_FOUND');
      if (r.method == 'GET') return _ok(m);
      return _change(m, body, p.length > 3 ? p[3] : '');
    }
    return no(404, 'NOT_FOUND');
  }

  http.Response _change(Json m, Json body, String what) {
    const known = {
      'details', 'submit', 'online', 'operating-settings', //
      'accept', 'decline', 'cancel', 'done',
    };
    if (!known.contains(what)) return no(404, 'NOT_FOUND');
    if (body.remove('expectedVersion') != m['recordVersion']) {
      return no(409, 'RECORD_CONFLICT');
    }
    switch (what) {
      case 'details' || 'submit':
        if (m['stage'] == 'p1Review') return no(409, 'STATE_CONFLICT');
        m.addAll(body);
        m['stage'] = what == 'submit' ? 'finalReview' : 'draft';
        m['online'] = false;
      case 'online':
        if (m['stage'] != 'verified') return no(409, 'STATE_CONFLICT');
        m['online'] = body['online'];
      case 'operating-settings':
        if (body['price'] != null) m['price'] = body['price'];
        for (final g in (body['gunService'] as List?) ?? const []) {
          (m['guns'] as List).firstWhere(
            (e) => e['id'] == g['id'],
          )['inService'] = g['inService'];
        }
      default:
        m.addAll(body);
        m['status'] = {
          'accept': 'accepted',
          'decline': 'declined',
          'cancel': 'cancelled',
          'done': 'done',
        }[what];
    }
    m['recordVersion'] = '${int.parse('${m['recordVersion']}') + 1}';
    return _ok(m);
  }
}
