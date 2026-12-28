import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:powerbunkhost/models/vehicle.dart';
import 'package:powerbunkhost/services/firestore_db.dart';

/// Keeps [EvCatalog] in step with the EV list in Firestore, so the admin
/// can add a car without a new app release.
///
/// Firestore layout (database "powerbunk"):
///   ev_models/{EvModel.id}   one document per model (see EvModel.toMap),
///                            plus `order` (int, picker position) and
///                            `hidden` (bool, take it out of the app).
///   app_config/ev_catalog    { version: int }. The admin raises it after
///                            any change; that is what tells phones to
///                            download the list again.
///
/// On each launch this reads the one version document. Only when the
/// number changed does it download every model (about 1,300 reads), and
/// it saves that list on the phone. Offline, or before the first
/// download, the app keeps using the list built into the app.
class EvCatalogSync {
  EvCatalogSync({FirebaseFirestore? db}) : _dbOverride = db;

  final FirebaseFirestore? _dbOverride;
  FirebaseFirestore get _db => _dbOverride ?? powerbunkDb();

  static const String modelsCollection = 'ev_models';
  static const String versionDoc = 'app_config/ev_catalog';
  static const String _fileName = 'ev_catalog.v1.json';

  int _version = 0;
  Future<void>? _initFuture;

  /// Safe to call many times: the work runs once.
  Future<void> init() => _initFuture ??= _start();

  Future<void> _start() async {
    await _loadLocal();
    await refresh();
  }

  // ---------- disk ----------

  Future<File> _file() async {
    final Directory dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_fileName');
  }

  Future<void> _loadLocal() async {
    try {
      final File f = await _file();
      if (!await f.exists()) return;
      final Map<String, dynamic> j =
          jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      final List<EvModel> list = [
        for (final Object? m in (j['models'] as List?) ?? const [])
          if (m is Map<String, dynamic>) ?EvModel.tryFromMap(m),
      ];
      if (list.isEmpty) return;
      _version = (j['version'] as num?)?.toInt() ?? 0;
      EvCatalog.replace(list);
      debugPrint('[ev-catalog] local: ${list.length} models, v$_version');
    } catch (e) {
      debugPrint('[ev-catalog] local file unreadable: $e');
    }
  }

  Future<void> _saveLocal(int version, List<EvModel> list) async {
    final File f = await _file();
    final File tmp = File('${f.path}.tmp');
    await tmp.writeAsString(
      jsonEncode({
        'version': version,
        'models': [for (final EvModel m in list) m.toMap()],
      }),
      flush: true,
    );
    await tmp.rename(f.path);
  }

  // ---------- network ----------

  @protected
  Future<int> fetchVersion() async {
    final v = await _db.doc(versionDoc).get();
    return (v.data()?['version'] as num?)?.toInt() ?? 0;
  }

  @protected
  Future<List<Map<String, dynamic>>> fetchModels() async {
    final q = await _db.collection(modelsCollection).get();
    return [for (final d in q.docs) d.data()];
  }

  /// Checks the version number and downloads the list if it changed.
  Future<void> refresh() async {
    try {
      final int remote = await fetchVersion().timeout(
        const Duration(seconds: 10),
      );
      if (remote == 0) {
        debugPrint('[ev-catalog] no online catalog yet, using built-in list');
        return;
      }
      if (remote == _version) {
        debugPrint('[ev-catalog] up to date (v$_version)');
        return;
      }
      final List<EvModel> list = fromDocs(
        await fetchModels().timeout(const Duration(seconds: 30)),
      );
      if (list.isEmpty) throw 'online catalog is empty';
      await _saveLocal(remote, list);
      _version = remote;
      EvCatalog.replace(list);
      debugPrint('[ev-catalog] downloaded: ${list.length} models, v$remote');
    } catch (e) {
      // Offline, rules not deployed yet, or a bad document: keep what
      // we have.
      debugPrint('[ev-catalog] check failed: $e');
    }
  }

  /// Turns Firestore documents into the picker list: hidden ones are
  /// dropped, broken ones skipped, and the rest put in `order` (models
  /// without an order go last, by brand and name).
  @visibleForTesting
  static List<EvModel> fromDocs(List<Map<String, dynamic>> docs) {
    const int noOrder = 1 << 30;
    final List<(int, EvModel)> rows = [
      for (final Map<String, dynamic> d in docs)
        if (d['hidden'] != true)
          if (EvModel.tryFromMap(d) case final EvModel m)
            ((d['order'] as num?)?.toInt() ?? noOrder, m),
    ];
    rows.sort((a, b) {
      final int byOrder = a.$1.compareTo(b.$1);
      if (byOrder != 0) return byOrder;
      final int byBrand = a.$2.brand.compareTo(b.$2.brand);
      return byBrand != 0 ? byBrand : a.$2.model.compareTo(b.$2.model);
    });
    return [for (final (int _, EvModel m) in rows) m];
  }
}
