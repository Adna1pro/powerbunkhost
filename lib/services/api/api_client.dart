import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

/// Address of the Powerbunk API (server/), given when the app is built:
///   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000
/// Empty = the app keeps using Firestore. Sign-in is Firebase in both cases.
const String kApiBaseUrl = String.fromEnvironment('API_BASE_URL');
const bool kUseApi = kApiBaseUrl != '';

class ApiException implements Exception {
  const ApiException(this.status, this.code, this.message);
  final int status;
  final String code;
  final String message;
  @override
  String toString() => 'ApiException($status $code: $message)';
}

/// Talks to the API. Every call carries the Firebase sign-in token, which the
/// server checks to know who is asking.
class ApiClient {
  ApiClient({
    this.baseUrl = kApiBaseUrl,
    http.Client? client,
    String? Function()? uid,
    Future<String?> Function()? token,
  }) : _http = client ?? http.Client(),
       _uid = uid ?? (() => FirebaseAuth.instance.currentUser?.uid),
       _token =
           token ??
           (() async => FirebaseAuth.instance.currentUser?.getIdToken());

  /// The one the app uses.
  static final ApiClient instance = ApiClient();

  final String baseUrl;
  final http.Client _http;
  final String? Function() _uid;
  final Future<String?> Function() _token;
  final Map<String, _Poller> _pollers = {};

  String? get uid => _uid();

  Future<Object?> get(String path) => send('GET', path);
  Future<Object?> post(String path, [Object? body]) =>
      _write('POST', path, body);
  Future<Object?> put(String path, Object body) => _write('PUT', path, body);
  Future<Object?> patch(String path, Object body) =>
      _write('PATCH', path, body);
  Future<Object?> delete(String path) => _write('DELETE', path);

  /// A write can change several lists, so all open ones refresh after it.
  Future<Object?> _write(String method, String path, [Object? body]) async {
    final Object? out = await send(method, path, body);
    for (final _Poller p in _pollers.values.toList()) {
      p.refresh();
    }
    return out;
  }

  @protected
  Future<Object?> send(String method, String path, [Object? body]) async {
    final http.Request req = http.Request(
      method,
      Uri.parse('$baseUrl/v1$path'),
    );
    final String? token = await _token();
    if (token != null) req.headers['authorization'] = 'Bearer $token';
    if (body != null) {
      req.headers['content-type'] = 'application/json';
      req.body = jsonEncode(body);
    }
    final http.Response res = await http.Response.fromStream(
      await _http.send(req).timeout(const Duration(seconds: 15)),
    ).timeout(const Duration(seconds: 30));
    final String text = utf8.decode(res.bodyBytes);
    if (res.statusCode < 300) return text.isEmpty ? null : jsonDecode(text);
    Object? err;
    try {
      err = jsonDecode(text);
    } catch (_) {} // e.g. an HTML page from a proxy
    throw ApiException(
      res.statusCode,
      err is Map ? '${err['error']}' : 'http',
      err is Map ? '${err['message']}' : 'HTTP ${res.statusCode}',
    );
  }

  /// Live data, like a Firestore snapshot stream: the current value first,
  /// then again whenever it changed. Asks the server every [every] while
  /// someone listens and the app is open, and right after each own write.
  Stream<Object?> watch(
    String path, {
    Duration every = const Duration(seconds: 10),
    Future<Object?> Function()? load, // default: get(path)
  }) {
    // Bound to the person signed in now; another account gets its own.
    final String? who = uid;
    final String key = '$who $path';
    late final StreamController<Object?> out;
    _Poller? poller;
    out = StreamController<Object?>(
      onListen: () {
        poller = _pollers[key] ??= _Poller(
          load: load ?? () => get(path),
          active: () => uid == who,
          every: every,
        );
        poller!.add(out);
      },
      onCancel: () {
        if (poller!.remove(out)) _pollers.remove(key);
      },
    );
    return out.stream;
  }
}

/// Loads one path again and again for all its listeners.
class _Poller {
  _Poller({required this.load, required this.active, required this.every});

  final Future<Object?> Function() load;
  final bool Function() active;
  final Duration every;

  final Set<StreamController<Object?>> _listeners = {};
  Timer? _timer;
  AppLifecycleListener? _life;
  bool _busy = false;
  bool _again = false;
  String? _last; // the last value as text; null = none yet

  void add(StreamController<Object?> c) {
    _listeners.add(c);
    if (_last != null) c.add(jsonDecode(_last!));
    if (_listeners.length == 1) {
      _start();
      _life = AppLifecycleListener(onShow: _start, onHide: _stop);
    }
  }

  /// true when nobody listens any more.
  bool remove(StreamController<Object?> c) {
    _listeners.remove(c);
    if (_listeners.isNotEmpty) return false;
    _stop();
    _life?.dispose();
    return true;
  }

  void _start() {
    _timer?.cancel();
    _timer = Timer.periodic(every, (_) => refresh());
    refresh();
  }

  void _stop() => _timer?.cancel();

  Future<void> refresh() async {
    // A write during a load: load once more, the answer may be older.
    if (_busy) {
      _again = true;
      return;
    }
    _busy = true;
    try {
      do {
        _again = false;
        if (!active()) return;
        final Object? value = await load();
        final String text = jsonEncode(value);
        if (_again || !active() || text == _last) continue;
        _last = text;
        for (final StreamController<Object?> c in _listeners.toList()) {
          c.add(jsonDecode(text));
        }
      } while (_again);
    } catch (e) {
      // Offline: keep showing the last value; the timer tries again.
      debugPrint('[api] refresh failed: $e');
    } finally {
      _busy = false;
    }
  }
}
