import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:powerbunkhost/models/vehicle.dart';
import 'package:powerbunkhost/services/firestore_db.dart';

/// The driver's EVs: users/{uid}/vehicles/{id}. At most one is active;
/// the active one decides which plugs the map shows.
class VehicleRepository {
  VehicleRepository({FirebaseFirestore? db}) : _db = db ?? powerbunkDb();

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col() {
    final String? uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw StateError('Not signed in');
    return _db.collection('users').doc(uid).collection('vehicles');
  }

  /// Live list, oldest first. Empty when nobody is logged in.
  Stream<List<Vehicle>> watch() {
    if (FirebaseAuth.instance.currentUser == null) {
      return const Stream<List<Vehicle>>.empty();
    }
    return _col().snapshots().map((snap) {
      final List<Vehicle> out = [
        for (final QueryDocumentSnapshot<Map<String, dynamic>> d in snap.docs)
          if (Vehicle.tryFromDoc(d) case final Vehicle v) v,
      ];
      out.sort(
        (a, b) => (a.addedAt ?? DateTime(2100)).compareTo(
          b.addedAt ?? DateTime(2100),
        ),
      );
      return out;
    });
  }

  /// Adds a vehicle and makes it the active one.
  Future<void> add({
    required VehicleType type,
    required String brand,
    required String model,
    required List<String> plugs,
  }) async {
    final CollectionReference<Map<String, dynamic>> col = _col();
    final QuerySnapshot<Map<String, dynamic>> others = await col
        .where('active', isEqualTo: true)
        .get();
    final WriteBatch batch = _db.batch();
    for (final QueryDocumentSnapshot<Map<String, dynamic>> d in others.docs) {
      batch.update(d.reference, {'active': false});
    }
    batch.set(col.doc(), {
      'type': type.name,
      'brand': brand.trim(),
      'model': model.trim(),
      'plugs': plugs,
      'active': true,
      'addedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  /// Makes [id] the active vehicle; null = "Any vehicle" (no plug filter).
  Future<void> setActive(String? id) async {
    final CollectionReference<Map<String, dynamic>> col = _col();
    final QuerySnapshot<Map<String, dynamic>> all = await col.get();
    final WriteBatch batch = _db.batch();
    for (final QueryDocumentSnapshot<Map<String, dynamic>> d in all.docs) {
      final bool on = d.id == id;
      if ((d.data()['active'] == true) != on) {
        batch.update(d.reference, {'active': on});
      }
    }
    await batch.commit();
  }

  Future<void> remove(String id) => _col().doc(id).delete();
}
