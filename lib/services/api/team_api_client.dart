import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:powerbunkhost/services/api/api_client.dart';

/// Address of the team's API with its version, given when the app is built:
///   flutter run --dart-define=POWERBUNK_API_BASE=https://host/api/v1
/// It wins over API_BASE_URL. Empty = this file is not used.
const String kTeamApiBase = String.fromEnvironment('POWERBUNK_API_BASE');
const bool kUseTeamApi = kTeamApiBase != '';

typedef JsonMap = Map<String, dynamic>;

/// Talks to the team's API. It differs from ours in four ways: answers are
/// wrapped in {success, record(s)}, long lists come in pages, a create
/// carries a "clientRef", and a change carries the version it is based on.
class TeamApiClient extends ApiClient {
  TeamApiClient({
    String baseUrl = kTeamApiBase,
    http.Client? client,
    super.uid,
    Future<String?> Function({bool fresh})? token,
  }) : _http = client ?? http.Client(),
       _token =
           token ??
           (({bool fresh = false}) async =>
               FirebaseAuth.instance.currentUser?.getIdToken(fresh)),
       super(baseUrl: baseUrl.replaceFirst(RegExp(r'/+$'), ''));

  /// The one the app uses.
  static final TeamApiClient instance = TeamApiClient();

  final http.Client _http;
  final Future<String?> Function({bool fresh}) _token;

  /// Call after a phone or Google login was added: the server reads them
  /// from the token, and the old token doesn't have them yet.
  Future<void> renewToken() => _token(fresh: true);

  @override
  Future<Object?> send(String method, String path, [Object? body]) async {
    final String? who = uid;
    http.Response res = await _once(method, path, body, await _token());
    if (res.statusCode == 401 && who != null && uid == who) {
      res = await _once(method, path, body, await _token(fresh: true));
    }
    Object? out;
    try {
      out = jsonDecode(utf8.decode(res.bodyBytes));
    } on FormatException {
      // An HTML page from a proxy, or nothing at all.
    }
    final bool ok = res.statusCode >= 200 && res.statusCode < 300;
    if (ok && out is JsonMap && out['success'] != false) return out;
    throw ApiException(
      ok ? 502 : res.statusCode,
      out is Map ? '${out['code']}' : 'INVALID_RESPONSE',
      out is Map ? '${out['message']}' : 'HTTP ${res.statusCode}',
    );
  }

  Future<http.Response> _once(
    String method,
    String path,
    Object? body,
    String? token,
  ) async {
    final http.Request req = http.Request(method, Uri.parse('$baseUrl$path'));
    req.headers['accept'] = 'application/json';
    if (token != null) req.headers['authorization'] = 'Bearer $token';
    if (body != null) {
      req.headers['content-type'] = 'application/json';
      req.body = jsonEncode(body);
    }
    return http.Response.fromStream(
      await _http.send(req).timeout(const Duration(seconds: 20)),
    ).timeout(const Duration(seconds: 30));
  }

  /// Sends a file to a link the server made. The link is the permission, so
  /// the sign-in token stays out of it.
  Future<void> sendFile(
    String url,
    Map<String, String> headers,
    Uint8List bytes,
  ) async {
    final http.Request req = http.Request('PUT', Uri.parse(url))
      ..headers.addAll(headers)
      ..bodyBytes = bytes;
    final http.Response res = await http.Response.fromStream(
      await _http.send(req).timeout(const Duration(seconds: 90)),
    ).timeout(const Duration(seconds: 30));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException(res.statusCode, 'UPLOAD_FAILED', 'Upload failed.');
    }
  }

  Future<JsonMap> map(String path) async => (await get(path))! as JsonMap;

  Future<JsonMap> record(String path) async =>
      (await map(path))['record'] as JsonMap;

  static List<JsonMap> _records(JsonMap m) => [
    for (final Object? r in (m['records'] as List?) ?? const [])
      if (r is JsonMap) r,
  ];

  /// A list the server gives in one piece.
  Future<List<JsonMap>> list(String path) async => _records(await map(path));

  /// A list the server gives in pages: all of them.
  Future<List<JsonMap>> pages(String path) async {
    final List<JsonMap> out = [];
    for (int page = 1; ; page++) {
      final String sep = path.contains('?') ? '&' : '?';
      final JsonMap m = await map('$path${sep}page=$page&limit=100');
      final List<JsonMap> got = _records(m);
      out.addAll(got);
      final Object? p = m['pagination'];
      final bool more =
          p is Map &&
          (p['hasMore'] == true ||
              ((p['totalPages'] as num?)?.toInt() ?? 0) > page);
      if (!more || got.isEmpty) return out;
    }
  }

  /// clientRef of every create that has no clear answer yet.
  final Map<String, String> _refs = {};
  static final Random _random = Random.secure();

  /// Creates a record. When the answer got lost (offline, timeout), sending
  /// the same thing again uses the same clientRef, so it is never added twice.
  Future<JsonMap> create(String path, JsonMap body) async {
    final String key = '$uid $path ${jsonEncode(body)}';
    final String ref = _refs[key] ??= [
      for (int i = 0; i < 16; i++)
        _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
    try {
      final Object? out = await post(path, {'clientRef': ref, ...body});
      _refs.remove(key);
      return (out! as JsonMap)['record'] as JsonMap;
    } on ApiException catch (e) {
      if (e.status < 500) _refs.remove(key); // a clear no
      rethrow;
    }
  }

  /// Changes a record that has versions, based on its newest version.
  Future<JsonMap> change(
    String method,
    String recordPath,
    String action,
    JsonMap body, {
    JsonMap? current,
  }) async {
    final JsonMap now = current ?? await record(recordPath);
    final JsonMap full = {
      'expectedVersion': '${now['recordVersion']}',
      ...body,
    };
    final String path = '$recordPath/$action';
    final Object? out = await switch (method) {
      'PUT' => put(path, full),
      'PATCH' => patch(path, full),
      _ => post(path, full),
    };
    return ((out! as JsonMap)['record'] as JsonMap?) ?? now;
  }
}
