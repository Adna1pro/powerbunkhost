import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:powerbunkhost/models/charger.dart';
import 'package:powerbunkhost/models/open_hours.dart';
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/services/firestore_db.dart';

/// public_chargers/{chargerId}: the part of a host's charger that every
/// driver may see. Only live chargers are here (the rules check that the
/// host's own charger doc is approved and live).
class PublicChargerRepository {
  PublicChargerRepository({FirebaseFirestore? db}) : _db = db ?? powerbunkDb();

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('public_chargers');

  /// What was last written per charger, so the same data is not re-sent.
  final Map<String, String> _sent = {};

  /// Every Powerbunk charger as a map station (id "pb_<chargerId>").
  // shortcut: reads the whole collection; switch to a geohash query when
  // there are more than ~500 live chargers.
  Stream<List<Station>> watch() => _col.snapshots().map(
    (snap) => [
      for (final QueryDocumentSnapshot<Map<String, dynamic>> d in snap.docs)
        if (_toStation(d) case final Station s) s,
    ],
  );

  static Station? _toStation(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final Map<String, dynamic> m = d.data();
    final double? lat = (m['lat'] as num?)?.toDouble();
    final double? lng = (m['lng'] as num?)?.toDouble();
    if (lat == null || lng == null) return null;
    return Station(
      id: 'pb_${d.id}',
      name: (m['name'] as String?) ?? 'Powerbunk charger',
      address: (m['address'] as String?) ?? '',
      lat: lat,
      lng: lng,
      connectors: [
        for (final Object? p in (m['plugs'] as List?) ?? const [])
          if (p is String) p,
      ],
      ports: (m['guns'] as num?)?.toInt() ?? 1,
      kwPerPort: const [],
      kwMax: null,
      operator: 'Powerbunk host',
      source: 'powerbunk',
      otherNames: const [],
      price: (m['price'] as num?)?.toInt(),
      hostUid: m['hostUid'] as String?,
      accepting: m['accepting'] == true,
      busy: m['busy'] == true,
      hours: OpenHours.fromMap(m['hours']),
    );
  }

  /// Keeps public_chargers in step with the host's chargers: live ones are
  /// written, the rest removed. [busyIds] = chargers with a driver now.
  Future<void> sync({
    required String uid,
    required List<Charger> chargers,
    required String firstName,
    required bool accepting,
    required Set<String> busyIds,
  }) async {
    for (final Charger c in chargers) {
      final bool live = c.stage == ChargerStage.live;
      final Map<String, dynamic> data = {
        'hostUid': uid,
        'name': c.displayName(firstName),
        'address': [
          c.addressTitle,
          c.addressSubtitle,
        ].where((e) => e.isNotEmpty).join(', '),
        'lat': c.lat,
        'lng': c.lng,
        'kind': c.kind.name,
        'plugs': c.plugs,
        'guns': c.gunCount,
        'price': c.price,
        'accepting': accepting,
        'busy': busyIds.contains(c.id),
        'hours': c.hours?.toMap(),
      };
      final String sig = live ? data.toString() : 'off';
      if (_sent[c.id] == sig) continue;
      try {
        if (live) {
          await _col.doc(c.id).set({
            ...data,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        } else if (_sent.containsKey(c.id) ||
            c.live ||
            c.status == Charger.approved) {
          // Paused, sent back to review, or suspended: off the map.
          await _col.doc(c.id).delete();
        }
        _sent[c.id] = sig;
      } catch (e) {
        debugPrint('[public] ${c.id}: $e');
      }
    }
  }

  /// Removes a deleted charger from the map.
  Future<void> remove(String chargerId) async {
    _sent.remove(chargerId);
    try {
      await _col.doc(chargerId).delete();
    } catch (e) {
      debugPrint('[public] remove $chargerId: $e');
    }
  }
}
