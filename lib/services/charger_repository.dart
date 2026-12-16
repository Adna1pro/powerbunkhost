// lib/services/charger_repository.dart
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:powerbunkhost/models/app_notification.dart';
import 'package:powerbunkhost/models/charger.dart';
import 'package:powerbunkhost/services/firestore_db.dart';

/// All reading and writing of users/{uid}/chargers lives here.
class ChargerRepository {
  ChargerRepository({FirebaseFirestore? db})
      : _db = db ?? powerbunkDb();

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      _db.collection('users').doc(uid).collection('chargers');

  CollectionReference<Map<String, dynamic>> _notifs(String uid) =>
      _db.collection('users').doc(uid).collection('notifications');

  /// Live list, oldest first. The UI updates by itself when it changes.
  Stream<List<Charger>> watchChargers(String uid) => _col(uid)
      .orderBy('createdAt')
      .snapshots()
      .map((s) => s.docs.map(Charger.fromDoc).toList());

  /// Empty name = remove the custom name (falls back to the automatic one).
  Future<void> setCustomName(String uid, String chargerId, String name) {
    final t = name.trim();
    return _col(uid).doc(chargerId).update({
      'customName': t.isEmpty ? FieldValue.delete() : t,
    });
  }

  /// Next number for "kind in locality": 1 for the first, then 2, 3...
  /// Filtered in Dart (a user has only a handful of chargers), which
  /// avoids needing a Firestore index.
  Future<int> _nextSeq(
      String uid,
      ChargerKind kind,
      String locality, {
        String? exceptId,
      }) async {
    final existing = (await _col(uid).get())
        .docs
        .where((d) => d.id != exceptId)
        .map(Charger.fromDoc)
        .where(
          (c) =>
      c.kind == kind &&
          c.locality.toLowerCase() == locality.toLowerCase(),
    );
    return existing.isEmpty
        ? 1
        : existing.map((c) => c.seq).reduce(math.max) + 1;
  }

  /// Saves a new charger and its "added" notification together.
  Future<Charger> addCharger(
      String uid, {
        required ChargerKind kind,
        required String property,
        required double lat,
        required double lng,
        required String addressTitle,
        required String addressSubtitle,
        required String locality,
      }) async {
    final seq = await _nextSeq(uid, kind, locality);

    final ref = _col(uid).doc(); // new id, nothing written yet
    final charger = Charger(
      id: ref.id,
      kind: kind,
      property: property,
      lat: lat,
      lng: lng,
      addressTitle: addressTitle,
      addressSubtitle: addressSubtitle,
      locality: locality,
      seq: seq,
    );

    final place = locality.isEmpty ? '' : ' in $locality';
    final batch = _db.batch();
    batch.set(ref, {
      ...charger.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.set(
      _notifs(uid).doc(),
      AppNotification.newDoc(
        type: NotifType.chargerAdded,
        title: 'Charger added',
        body: 'A ${kind.label}$place has been added successfully.',
        chargerId: ref.id,
      ),
    );
    await batch.commit();
    return charger;
  }

  /// Changes type, property and location of an existing charger.
  /// Keeps its custom name and its position in the list (createdAt).
  /// The automatic number (seq) is recomputed only if the kind or the
  /// locality changed. A new location or type sends the charger back to
  /// "under review" so the team checks it again.
  Future<void> updateCharger(
      String uid,
      String chargerId, {
        required ChargerKind kind,
        required String property,
        required double lat,
        required double lng,
        required String addressTitle,
        required String addressSubtitle,
        required String locality,
      }) async {
    final ref = _col(uid).doc(chargerId);
    final snap = await ref.get();
    if (!snap.exists) {
      throw StateError('This charger no longer exists.');
    }
    final current = Charger.fromDoc(snap);

    int seq = current.seq;
    final bool changed = current.kind != kind ||
        current.locality.toLowerCase() != locality.toLowerCase();
    if (changed) {
      seq = await _nextSeq(uid, kind, locality, exceptId: chargerId);
    }

    final bool critical = current.kind != kind ||
        (current.lat - lat).abs() > 1e-6 ||
        (current.lng - lng).abs() > 1e-6;
    final bool backToReview = critical && current.status != Charger.underReview;

    await ref.update({
      'kind': kind.name,
      'property': property,
      'lat': lat,
      'lng': lng,
      'addressTitle': addressTitle,
      'addressSubtitle': addressSubtitle,
      'locality': locality,
      'seq': seq,
      if (backToReview) 'status': Charger.underReview,
    });
  }

  /// Tells the host (in the app) when the team has moved a charger on, once
  /// per stage. A verified charger also goes live automatically.
  Future<void> announceStage(String uid, Charger c) async {
    final ChargerStage s = c.stage;
    // "Add details" right after listing is not news; only after approval.
    if (s == ChargerStage.addDetails && c.status != Charger.approved) return;
    final String? key = switch (s) {
      ChargerStage.addDetails => 'addDetails',
      ChargerStage.verified || ChargerStage.live => 'live',
      ChargerStage.changesNeeded => 'changesNeeded',
      ChargerStage.rejected => 'rejected',
      _ => null,
    };
    if (key == null || c.notifiedStage == key) return;

    final String what =
        '${c.kind.label}${c.locality.isEmpty ? '' : ' in ${c.locality}'}';
    final String note = (c.note ?? '').trim();
    final (NotifType, String, String) msg = switch (key) {
      'addDetails' => (
      NotifType.chargerApproved,
      'Charger approved',
      'Your $what is approved. Add its details to go live.'
      ),
      'live' => (
      NotifType.chargerLive,
      'Your charger is live',
      'Your $what is verified and live.'
      ),
      'changesNeeded' => (
      NotifType.changesNeeded,
      'Changes needed',
      note.isEmpty ? 'Please review the details of your $what.' : note
      ),
      _ => (
      NotifType.info,
      'Charger not approved',
      note.isEmpty ? 'Your $what could not be approved.' : note
      ),
    };

    final batch = _db.batch();
    batch.update(_col(uid).doc(c.id), {
      'notifiedStage': key,
      if (s == ChargerStage.verified) 'live': true,
    });
    batch.set(
      _notifs(uid).doc(),
      AppNotification.newDoc(
        type: msg.$1,
        title: msg.$2,
        body: msg.$3,
        chargerId: c.id,
      ),
    );
    await batch.commit();
  }
  /// Phase 2 answers saved on this charger (empty if none).
  Future<Map<String, dynamic>> loadDetails(String uid, String id) async {
    final snap = await _col(uid).doc(id).get();
    final d = snap.data()?['details'];
    return d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
  }

  /// Host switch: pause or resume a verified charger.
  Future<void> setLive(String uid, String id, bool live) =>
      _col(uid).doc(id).update({'live': live});

  /// Edits the charger's single entry in details.chargers.
  Future<void> _patchCharger(
      String uid,
      String id,
      Map<String, dynamic> Function(Map<String, dynamic>) change,
      ) {
    final ref = _col(uid).doc(id);
    return _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final details =
      Map<String, dynamic>.from((snap.data()?['details'] as Map?) ?? {});
      final list = List<dynamic>.from((details['chargers'] as List?) ?? []);
      if (list.isEmpty) throw StateError('No details saved for this charger.');
      list[0] = change(Map<String, dynamic>.from(list[0] as Map));
      details['chargers'] = list;
      tx.update(ref, {'details': details});
    });
  }

  Future<void> setGunInService(
      String uid, String id, String gunId, bool inService) =>
      _patchCharger(uid, id, (c) {
        final guns = [
          for (final g in (c['guns'] as List? ?? const []))
                () {
              final m = Map<String, dynamic>.from(g as Map);
              return m['id'] == gunId ? {...m, 'inService': inService} : m;
            }(),
        ];
        return {...c, 'guns': guns};
      });

  Future<void> setPrice(String uid, String id, int price) =>
      _patchCharger(uid, id, (c) => {...c, 'price': price});
  /// Deletes one charger and the "charger added" notification(s) about it.
  Future<void> deleteCharger(String uid, String chargerId) async {
    final related =
    await _notifs(uid).where('chargerId', isEqualTo: chargerId).get();
    final batch = _db.batch();
    batch.delete(_col(uid).doc(chargerId));
    for (final d in related.docs) {
      batch.delete(d.reference);
    }
    await batch.commit();
  }

  /// Deletes every charger of this user (used by "Delete account").
  Future<void> deleteAllChargers(String uid) async {
    final docs = (await _col(uid).get()).docs;
    // Off the public map first (allowed while the account still exists).
    for (final d in docs) {
      try {
        await _db.collection('public_chargers').doc(d.id).delete();
      } catch (_) {}
    }
    // A batch holds up to 500 writes.
    for (var i = 0; i < docs.length; i += 400) {
      final batch = _db.batch();
      for (final d in docs.skip(i).take(400)) {
        batch.delete(d.reference);
      }
      await batch.commit();
    }
  }
}