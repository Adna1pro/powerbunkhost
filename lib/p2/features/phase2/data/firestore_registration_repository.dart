import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:powerbunkhost/services/charger_repository.dart';
import '../models/models.dart';
import 'repositories.dart';
import 'dart:async';

/// Phase 2 answers live in users/{uid}/chargers/{id}.details.
class FirestoreRegistrationRepository implements RegistrationRepository {
  FirestoreRegistrationRepository(this._doc);

  final DocumentReference<Map<String, dynamic>> _doc;

  @override
  Future<Registration?> load() async {
    final snap = await _doc.get();
    return fromCharger(snap.data());
  }

  /// The answers saved on a charger (its Firestore or API map).
  static Registration? fromCharger(Map<String, dynamic>? charger) {
    final d = charger?['details'];
    if (d is! Map || d.isEmpty) return null;
    final r = Registration.fromJson(Map<String, dynamic>.from(d));
    // Reopened after a submit (changes needed, or approved earlier):
    // allow editing and submitting again.
    final bool wasSent =
        r.status == RegStatus.finalReview || r.status == RegStatus.verified;
    final bool inFinalCheck = charger?['status'] == 'under_review';
    return wasSent && !inFinalCheck
        ? r.copyWith(status: RegStatus.corrections)
        : r;
  }

  @override
  Future<void> save(Registration r) => _doc.update({
    'details': r.toJson(),
    // Submitting: send it to the team's final check.
    if (r.status == RegStatus.finalReview) ...{
      'status': 'under_review',
      'detailsVersion': 2,
      // So the host is told again when this version is checked.
      'notifiedStage': FieldValue.delete(),
    },
  });
}

/// Phase 2 answers of a change to a charger that was already sent. They
/// stay beside the current details until the host sends them.
class ChargerChangeRepository implements RegistrationRepository {
  ChargerChangeRepository(this._chargers, this._uid, this._id);

  final ChargerRepository _chargers;
  final String _uid;
  final String _id;

  @override
  Future<Registration?> load() async {
    final d = await _chargers.loadChangeDetails(_uid, _id);
    // "corrections" = filled in and allowed to be sent again.
    return d == null
        ? null
        : Registration.fromJson(d).copyWith(status: RegStatus.corrections);
  }

  @override
  Future<void> save(Registration r) => r.status == RegStatus.finalReview
      ? _chargers.submitChange(_uid, _id, r.toJson())
      : _chargers.saveChangeDetails(_uid, _id, r.toJson());
}
