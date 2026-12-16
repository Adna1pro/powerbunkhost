import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:powerbunkhost/models/charge_session.dart';
import 'package:powerbunkhost/services/firestore_db.dart';

/// Charges the driver logged by hand (at any charger, not only Powerbunk):
/// users/{uid}/sessions/{id}. Green impact adds them to Powerbunk ones.
class SessionRepository {
  SessionRepository({FirebaseFirestore? db}) : _db = db ?? powerbunkDb();

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col() {
    final String? uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw StateError('Not signed in');
    return _db.collection('users').doc(uid).collection('sessions');
  }

  /// Newest first. Empty when nobody is signed in.
  Stream<List<ChargeSession>> watch() {
    if (FirebaseAuth.instance.currentUser == null) {
      return const Stream<List<ChargeSession>>.empty();
    }
    return _col().snapshots().map((snap) {
      final List<ChargeSession> out = [
        for (final QueryDocumentSnapshot<Map<String, dynamic>> d in snap.docs)
          if (ChargeSession.tryFromDoc(d) case final ChargeSession s) s,
      ];
      out.sort((a, b) => b.at.compareTo(a.at));
      return out;
    });
  }

  Future<void> add({
    required double kwh,
    required int cost,
    required String name,
  }) {
    return _col()
        .add({
          'kwh': kwh,
          'cost': cost,
          'name': name.trim(),
          'at': FieldValue.serverTimestamp(),
        })
        .then((_) {});
  }

  Future<void> delete(String id) => _col().doc(id).delete();
}
