import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:powerbunkhost/models/saved_charger.dart';
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/services/firestore_db.dart';

/// Reads and writes the host's saved stations: users/{uid}/saved/{stationId}.
class SavedRepository {
  SavedRepository({FirebaseFirestore? db}) : _db = db ?? powerbunkDb();

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col() {
    final String? uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw StateError('Not signed in');
    return _db.collection('users').doc(uid).collection('saved');
  }

  static String cut(String s, int max) =>
      s.length <= max ? s : s.substring(0, max);

  /// Live list of everything the host saved. Empty when nobody is logged in.
  Stream<List<SavedCharger>> watch() {
    if (FirebaseAuth.instance.currentUser == null) {
      return const Stream<List<SavedCharger>>.empty();
    }
    return _col().snapshots().map((snap) {
      final List<SavedCharger> out = [];
      for (final QueryDocumentSnapshot<Map<String, dynamic>> d in snap.docs) {
        final SavedCharger? s = SavedCharger.tryFromDoc(d);
        if (s != null) out.add(s);
      }
      return out;
    });
  }

  Future<void> save(Station s, {String? tag, String label = ''}) {
    return _col().doc(s.id).set({
      'stationId': s.id,
      'name': cut(s.name, 190),
      'address': cut(s.address, 290),
      'lat': s.lat,
      'lng': s.lng,
      'tag': tag,
      'label': cut(label.trim(), SavedCharger.maxLabel),
      'savedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Changes only the tag and the label of an already saved station.
  Future<void> setTag(String stationId, {String? tag, String label = ''}) {
    return _col().doc(stationId).update({
      'tag': tag,
      'label': cut(label.trim(), SavedCharger.maxLabel),
    });
  }

  Future<void> remove(String stationId) => _col().doc(stationId).delete();
}