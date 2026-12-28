import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/services/firestore_db.dart';

/// Views, Directions taps and saves on Powerbunk chargers, for the host's
/// dashboard. One record per driver, per charger, per day and per kind
/// (public_chargers/{id}/events/{uid}_{yyyymmdd}_{kind}), so repeat taps
/// can't inflate the numbers.
class EngagementRepository {
  EngagementRepository({FirebaseFirestore? db}) : _db = db ?? powerbunkDb();

  final FirebaseFirestore _db;
  static const List<String> kinds = ['view', 'directions', 'save'];
  final Set<String> _done = {}; // already sent in this session

  /// "20261228"
  static String dayOf(DateTime n) =>
      '${n.year}${n.month.toString().padLeft(2, '0')}'
      '${n.day.toString().padLeft(2, '0')}';

  Future<void> log(Station s, String kind) async {
    final String? uid = FirebaseAuth.instance.currentUser?.uid;
    if (!s.isPowerbunk || uid == null || s.hostUid == uid) return;
    final String day = dayOf(DateTime.now());
    final String id = '${uid}_${day}_$kind';
    if (!_done.add('${s.chargerId}/$id')) return;
    try {
      await _db
          .collection('public_chargers')
          .doc(s.chargerId)
          .collection('events')
          .doc(id)
          .set({
            'uid': uid,
            'day': day,
            'kind': kind,
            'at': FieldValue.serverTimestamp(),
          });
    } catch (e) {
      // Already counted today (the rules refuse a second write): fine.
      debugPrint('[engagement] $kind: $e');
    }
  }

  /// Totals per kind over the given chargers (the host's own).
  Future<Map<String, int>> totals(List<String> chargerIds) async {
    final Map<String, int> out = {for (final String k in kinds) k: 0};
    for (final String id in chargerIds) {
      for (final String k in kinds) {
        try {
          final AggregateQuerySnapshot a = await _db
              .collection('public_chargers')
              .doc(id)
              .collection('events')
              .where('kind', isEqualTo: k)
              .count()
              .get();
          out[k] = out[k]! + (a.count ?? 0);
        } catch (e) {
          debugPrint('[engagement] totals $id/$k: $e');
        }
      }
    }
    return out;
  }
}
