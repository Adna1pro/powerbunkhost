import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:powerbunkhost/models/app_notification.dart';
import 'package:powerbunkhost/models/app_user.dart';
import 'package:powerbunkhost/services/firestore_db.dart';

class UserRepository {
  UserRepository({FirebaseFirestore? db}) : _db = db ?? powerbunkDb();

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _userRef(String uid) =>
      _db.collection('users').doc(uid);

  /// Call right after login. Safe to call many times:
  /// it only creates things the first time.
  Future<AppUser> ensureUser(User fbUser, {String? phone}) async {
    final ref = _userRef(fbUser.uid);
    final snap = await ref.get();
    if (snap.exists) return AppUser.fromDoc(snap);

    final user = AppUser(
      uid: fbUser.uid,
      phone: fbUser.phoneNumber ?? phone ?? '',
    );

    // A batch saves both writes together, or neither.
    final batch = _db.batch();
    batch.set(ref, user.toNewDoc());
    batch.set(
      ref.collection('notifications').doc(),
      AppNotification.newDoc(
        type: NotifType.completeProfile,
        title: 'Hey! Let us know you better',
        body:
            'Complete your profile with your name and email. '
            'It takes less than a minute.',
      ),
    );
    await batch.commit();
    return user;
  }

  /// Called after every login. Creates users/{uid} the first time (taking the
  /// name, email and photo from the Google / email account) and fills in
  /// anything still empty on later logins. The email is the account's identity;
  /// the uid is only the hidden key of the document.
  Future<AppUser> syncFromAuth(User u) async {
    final ref = _userRef(u.uid);
    final snap = await ref.get();
    final String email = (u.email ?? '').trim();
    final String name = (u.displayName ?? '').trim();

    if (!snap.exists) {
      final user = AppUser(
        uid: u.uid,
        phone: u.phoneNumber ?? '',
        name: name,
        email: email,
        photoUrl: u.photoURL,
        phoneVerified: u.phoneNumber != null,
      );
      final batch = _db.batch();
      batch.set(ref, user.toNewDoc());
      if (!user.isProfileComplete) {
        batch.set(
          ref.collection('notifications').doc(),
          AppNotification.newDoc(
            type: NotifType.completeProfile,
            title: 'Hey! Let us know you better',
            body:
                'Complete your profile with your name. '
                'It takes less than a minute.',
          ),
        );
      }
      await batch.commit();
      return user;
    }

    final AppUser cur = AppUser.fromDoc(snap);
    final updates = <String, dynamic>{};
    if (cur.email.isEmpty && email.isNotEmpty) updates['email'] = email;
    if (cur.name.isEmpty && name.isNotEmpty) updates['name'] = name;
    if ((cur.photoUrl ?? '').isEmpty && (u.photoURL ?? '').isNotEmpty) {
      updates['photoUrl'] = u.photoURL;
    }
    if (updates.isEmpty) return cur;

    updates['updatedAt'] = FieldValue.serverTimestamp();
    await ref.update(updates);
    final merged = cur.copyWith(
      name: updates['name'] as String?,
      email: updates['email'] as String?,
      photoUrl: updates['photoUrl'] as String?,
    );
    if (merged.isProfileComplete) {
      final q = await ref
          .collection('notifications')
          .where('type', isEqualTo: NotifType.completeProfile.name)
          .get();
      if (q.docs.isNotEmpty) {
        final batch = _db.batch();
        for (final d in q.docs) {
          batch.delete(d.reference);
        }
        await batch.commit();
      }
    }
    return merged;
  }

  /// Saves the mobile number. [verified] = checked by SMS. [acceptedTerms] =
  /// the person just agreed to the Terms and the Privacy Policy.
  Future<void> setPhone(
    String uid,
    String phoneE164, {
    bool verified = false,
    bool acceptedTerms = false,
  }) => _userRef(uid).set({
    'phone': phoneE164,
    'phoneVerified': verified,
    if (acceptedTerms) 'termsAcceptedAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
  }, SetOptions(merge: true));

  /// People this user blocked. Neither can send the other a request (see
  /// notBlocked() in firestore.rules).
  Stream<Set<String>> watchBlocked(String uid) => _userRef(uid)
      .collection('blocked')
      .snapshots()
      .map((s) => {for (final d in s.docs) d.id});

  Future<void> block(String uid, String otherUid) => _userRef(uid)
      .collection('blocked')
      .doc(otherUid)
      .set({'blockedAt': FieldValue.serverTimestamp()});

  Future<void> unblock(String uid, String otherUid) =>
      _userRef(uid).collection('blocked').doc(otherUid).delete();

  /// Live updates: the UI rebuilds when the document changes.
  Stream<AppUser?> watchUser(String uid) => _userRef(
    uid,
  ).snapshots().map((s) => s.exists ? AppUser.fromDoc(s) : null);
  Stream<List<AppNotification>> watchNotifications(String uid) => _userRef(uid)
      .collection('notifications')
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map(AppNotification.fromDoc).toList());

  Future<AppUser?> getUser(String uid) async {
    final s = await _userRef(uid).get();
    return s.exists ? AppUser.fromDoc(s) : null;
  }

  /// Saves name/email (and the photo when [setPhoto] is true).
  /// Once both name and email exist, the "complete your profile"
  /// notification is removed automatically.
  Future<void> updateProfile(
    String uid, {
    required String name,
    required String email,
    String? photoUrl,
    bool setPhoto = false,
  }) async {
    await _userRef(uid).update({
      'name': name,
      'email': email,
      if (setPhoto) 'photoUrl': photoUrl,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    if (name.isNotEmpty && email.isNotEmpty) {
      final q = await _userRef(uid)
          .collection('notifications')
          .where('type', isEqualTo: NotifType.completeProfile.name)
          .get();
      if (q.docs.isEmpty) return;
      final batch = _db.batch();
      for (final d in q.docs) {
        batch.delete(d.reference);
      }
      await batch.commit();
    }
  }

  /// Host switch "Accepting requests".
  Future<void> setAccepting(String uid, bool on) =>
      _userRef(uid).set({'accepting': on}, SetOptions(merge: true));

  Future<void> deleteNotification(String uid, String id) =>
      _userRef(uid).collection('notifications').doc(id).delete();

  /// "Delete account": everything about this person except their chargers
  /// (ChargerRepository.deleteAllChargers).
  ///
  /// Charging requests are also the other person's history and the host's
  /// earnings, so they stay with this person's details taken out.
  /// Firestore does not delete sub-collections by itself, so we do it here.
  Future<void> deleteUserData(String uid) async {
    await _eraseFromRequests(uid);
    await _deleteAll(
      _db.collection('reports').where('uid', isEqualTo: uid),
    );
    try {
      await _deleteAll(
        _db.collectionGroup('events').where('uid', isEqualTo: uid),
      );
    } catch (e) {
      // Needs the index in firestore.indexes.json. These are only counters
      // under a random id, so a missing index must not stop the deletion.
      debugPrint('Deleting logged views failed: $e');
    }
    // 'sessions' = charges logged for Green impact. (A5)
    for (final String sub in const [
      'notifications',
      'saved',
      'vehicles',
      'sessions',
      'blocked',
    ]) {
      await _deleteAll(_userRef(uid).collection(sub));
    }
    await _userRef(uid).delete();
  }

  Future<void> _eraseFromRequests(String uid) async {
    final requests = _db.collection('requests');
    Future<void> erase(String role, Map<String, Object?> blank) async {
      final docs = (await requests.where(role, isEqualTo: uid).get()).docs;
      await _inBatches(docs, (batch, d) {
        final Object? status = d.data()['status'];
        batch.update(d.reference, {
          ...blank,
          if (status == 'pending' || status == 'accepted')
            'status': 'cancelled',
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    }

    await erase('driverUid', const {
      'driverUid': '',
      'driverName': '',
      'driverPhone': '',
      'vehicle': '',
      'note': '',
    });
    await erase('hostUid', const {
      'hostUid': '',
      'hostPhone': null,
      'lat': null,
      'lng': null,
      'chargerName': 'Deleted charger',
    });
  }

  Future<void> _deleteAll(Query<Map<String, dynamic>> q) async =>
      _inBatches((await q.get()).docs, (b, d) => b.delete(d.reference));

  /// A batch holds up to 500 writes.
  Future<void> _inBatches(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
    void Function(WriteBatch, QueryDocumentSnapshot<Map<String, dynamic>>) add,
  ) async {
    for (var i = 0; i < docs.length; i += 400) {
      final batch = _db.batch();
      for (final d in docs.skip(i).take(400)) {
        add(batch, d);
      }
      await batch.commit();
    }
  }
}
