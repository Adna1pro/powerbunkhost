// lib/services/charger_repository.dart
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:powerbunkhost/models/app_notification.dart';
import 'package:powerbunkhost/models/charger.dart';
import 'package:powerbunkhost/models/charger_change.dart';
import 'package:powerbunkhost/p2/features/phase2/data/firestore_registration_repository.dart';
import 'package:powerbunkhost/p2/features/phase2/data/photo_store.dart';
import 'package:powerbunkhost/p2/features/phase2/data/repositories.dart';
import 'package:powerbunkhost/services/firestore_db.dart';

/// All reading and writing of users/{uid}/chargers lives here.
class ChargerRepository {
  ChargerRepository({FirebaseFirestore? db}) : _db = db ?? powerbunkDb();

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
    final existing = (await _col(uid).get()).docs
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

  /// "Your AC Charger in Velachery is added." (H12)
  static String addedText(ChargerKind kind, String locality) =>
      'Your ${kind.label}${locality.isEmpty ? '' : ' in $locality'} is added.';

  /// Where the Phase 2 answers of a new charger are kept.
  RegistrationRepository registrationFor(String uid, String id) =>
      FirestoreRegistrationRepository(_col(uid).doc(id));

  /// Where this charger's photos go. Null = this server can't keep photos.
  PhotoStore? photosFor(String id) => null;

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
        body: addedText(kind, locality),
        chargerId: ref.id,
      ),
    );
    await batch.commit();
    return charger;
  }

  /// Saves the first half of a change (type, property, location) and
  /// prepares the second half (Phase 2). Returns the charger with the new
  /// basics, ready to open Phase 2 with.
  ///
  /// A charger that was already sent keeps its current details, so drivers
  /// see no half-finished change: the new answers wait in "draft" until
  /// [submitChange]. One that was never sent is simply updated.
  Future<Charger> startChange(
    String uid,
    String chargerId,
    ChargerBasics next,
  ) async {
    final ref = _col(uid).doc(chargerId);
    final snap = await ref.get();
    final Map<String, dynamic>? data = snap.data();
    if (data == null) throw StateError('This charger no longer exists.');
    final Charger current = Charger.fromDoc(snap);
    final Map<String, dynamic>? details = detailsForChange(
      next: next,
      currentKind: current.kind,
      currentProperty: current.property,
      details: data['details'],
      draft: data['draft'],
    );

    if (current.isSubmitted) {
      await ref.update({
        'draft': {...next.toMap(), if (details != null) 'details': details},
      });
    } else {
      final bool critical =
          current.kind != next.kind ||
          (current.lat - next.lat).abs() > 1e-6 ||
          (current.lng - next.lng).abs() > 1e-6;
      await ref.update({
        ...next.toMap(),
        'seq': await _seqFor(uid, current, next),
        'details': details ?? <String, dynamic>{},
        if (critical && current.status != Charger.underReview)
          'status': Charger.underReview,
      });
    }
    return current.withBasics(next);
  }

  /// The automatic number changes only with the kind or the locality.
  Future<int> _seqFor(String uid, Charger current, ChargerBasics next) async =>
      current.kind != next.kind ||
          current.locality.toLowerCase() != next.locality.toLowerCase()
      ? _nextSeq(uid, next.kind, next.locality, exceptId: current.id)
      : current.seq;

  /// Phase 2 answers of a change that is not sent yet (null = none).
  Future<Map<String, dynamic>?> loadChangeDetails(String uid, String id) async {
    final Object? draft = (await _col(uid).doc(id).get()).data()?['draft'];
    final Object? d = draft is Map ? draft['details'] : null;
    return d is Map && d.isNotEmpty ? Map<String, dynamic>.from(d) : null;
  }

  Future<void> saveChangeDetails(
    String uid,
    String id,
    Map<String, dynamic> details,
  ) => _col(uid).doc(id).update({'draft.details': details});

  /// Sends a change: the new basics and details replace the old ones in one
  /// write, and the charger goes back to review.
  Future<void> submitChange(
    String uid,
    String id,
    Map<String, dynamic> details,
  ) async {
    final ref = _col(uid).doc(id);
    final snap = await ref.get();
    final ChargerBasics? next = ChargerBasics.fromMap(snap.data()?['draft']);
    if (next == null) throw StateError('There is no change to send.');
    await ref.update({
      ...next.toMap(),
      'seq': await _seqFor(uid, Charger.fromDoc(snap), next),
      'details': details,
      'detailsVersion': 2,
      'status': Charger.underReview,
      'draft': FieldValue.delete(),
      // So the host is told again when this version is checked.
      'notifiedStage': FieldValue.delete(),
    });
  }

  Future<void> discardChange(String uid, String id) =>
      _col(uid).doc(id).update({'draft': FieldValue.delete()});

  /// Tells the host (in the app) when the team has moved a charger on, once
  /// per stage. A verified charger also goes live automatically.
  Future<void> announceStage(String uid, Charger c) async {
    final StageNews? news = StageNews.of(c);
    if (news == null) return;
    final batch = _db.batch();
    batch.update(_col(uid).doc(c.id), {
      'notifiedStage': news.key,
      if (c.stage == ChargerStage.verified) 'live': true,
    });
    batch.set(
      _notifs(uid).doc(),
      AppNotification.newDoc(
        type: news.type,
        title: news.title,
        body: news.body,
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
      final details = Map<String, dynamic>.from(
        (snap.data()?['details'] as Map?) ?? {},
      );
      final list = List<dynamic>.from((details['chargers'] as List?) ?? []);
      if (list.isEmpty) throw StateError('No details saved for this charger.');
      list[0] = change(Map<String, dynamic>.from(list[0] as Map));
      details['chargers'] = list;
      tx.update(ref, {'details': details});
    });
  }

  Future<void> setGunInService(
    String uid,
    String id,
    String gunId,
    bool inService,
  ) => _patchCharger(uid, id, (c) {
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
    final related = await _notifs(
      uid,
    ).where('chargerId', isEqualTo: chargerId).get();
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

/// The message a host gets when the team has moved a charger on.
class StageNews {
  const StageNews(this.key, this.type, this.title, this.body);

  /// Saved as "notifiedStage", so each stage is announced once.
  final String key;
  final NotifType type;
  final String title;
  final String body;

  /// Null = nothing (new) to tell.
  static StageNews? of(Charger c) {
    final ChargerStage s = c.stage;
    // "Add details" right after listing is not news; only after approval.
    if (s == ChargerStage.addDetails && c.status != Charger.approved) {
      return null;
    }
    final String? key = switch (s) {
      ChargerStage.addDetails => 'addDetails',
      ChargerStage.verified || ChargerStage.live => 'live',
      ChargerStage.changesNeeded => 'changesNeeded',
      ChargerStage.rejected => 'rejected',
      _ => null,
    };
    if (key == null || c.notifiedStage == key) return null;

    final String what =
        '${c.kind.label}${c.locality.isEmpty ? '' : ' in ${c.locality}'}';
    final String note = (c.note ?? '').trim();
    return switch (key) {
      'addDetails' => StageNews(
        key,
        NotifType.chargerApproved,
        'Charger approved',
        'Your $what is approved. Add its details to go live.',
      ),
      'live' => StageNews(
        key,
        NotifType.chargerLive,
        'Your charger is live',
        'Your $what is verified and live.',
      ),
      'changesNeeded' => StageNews(
        key,
        NotifType.changesNeeded,
        'Your charger needs a fix',
        note.isEmpty ? 'Please review the details of your $what.' : note,
      ),
      _ => StageNews(
        key,
        NotifType.info,
        'Charger not approved',
        note.isEmpty ? 'Your $what could not be approved.' : note,
      ),
    };
  }
}
