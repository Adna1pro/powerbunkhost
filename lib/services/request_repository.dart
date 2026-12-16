import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:powerbunkhost/models/charge_request.dart';
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/services/firestore_db.dart';

/// requests/{id}: drivers create them, hosts answer them.
/// The rules let a driver only cancel, and a host only accept, decline or
/// mark done (see firestore.rules).
class RequestRepository {
  RequestRepository({FirebaseFirestore? db}) : _db = db ?? powerbunkDb();

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('requests');

  String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  static List<ChargeRequest> _list(QuerySnapshot<Map<String, dynamic>> s) {
    final List<ChargeRequest> out = [
      for (final QueryDocumentSnapshot<Map<String, dynamic>> d in s.docs)
        if (ChargeRequest.tryFromDoc(d) case final ChargeRequest r) r,
    ];
    // Newest first. Sorted here, not in the query, so no index is needed.
    out.sort((a, b) => b.createdAt!.compareTo(a.createdAt!));
    return out;
  }

  /// The driver's own requests.
  Stream<List<ChargeRequest>> watchMine() {
    final String? uid = _uid;
    if (uid == null) return const Stream.empty();
    return _col.where('driverUid', isEqualTo: uid).snapshots().map(_list);
  }

  /// Requests to this host's chargers.
  // shortcut: loads every request ever sent to the host; add a date filter
  // (needs a composite index) once hosts have hundreds.
  Stream<List<ChargeRequest>> watchHosting(String uid) =>
      _col.where('hostUid', isEqualTo: uid).snapshots().map(_list);

  Stream<ChargeRequest?> watchOne(String id) =>
      _col.doc(id).snapshots().map(ChargeRequest.tryFromDoc);

  /// Sends a request to a Powerbunk charger. Returns its id.
  Future<String> send({
    required Station charger,
    required String driverName,
    required String driverPhone,
    required String vehicle,
    required List<String> plugs,
    required int etaMin,
    required String note,
  }) async {
    final String? uid = _uid;
    if (uid == null) throw StateError('Not signed in');
    final DocumentReference<Map<String, dynamic>> ref = _col.doc();
    await ref.set({
      'status': RequestStatus.pending.name,
      'driverUid': uid,
      'driverName': driverName.trim(),
      'driverPhone': driverPhone,
      'hostUid': charger.hostUid,
      'chargerId': charger.chargerId,
      'chargerName': charger.name,
      'lat': charger.lat,
      'lng': charger.lng,
      'vehicle': vehicle,
      'plugs': plugs,
      'etaMin': etaMin,
      'note': note.trim(),
      'price': charger.price,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  Future<void> _set(String id, RequestStatus s, [Map<String, Object?>? more]) =>
      _col.doc(id).update({
        'status': s.name,
        'updatedAt': FieldValue.serverTimestamp(),
        ...?more,
      });

  Future<void> cancel(String id) => _set(id, RequestStatus.cancelled);
  Future<void> decline(String id) => _set(id, RequestStatus.declined);

  /// The driver gets the host's number to call on the way.
  Future<void> accept(String id, {required String hostPhone}) =>
      _set(id, RequestStatus.accepted, {'hostPhone': hostPhone});

  /// [amount] = ₹ the driver paid at the charger (for the host's earnings).
  Future<void> done(String id, {int? amount}) =>
      _set(id, RequestStatus.done, {if (amount != null) 'amount': amount});
}
