import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:powerbunkhost/models/doc_date.dart';

/// A person who has logged in. Lives at users/{uid}.
class AppUser {
  const AppUser({
    required this.uid,
    required this.phone,
    this.name = '',
    this.email = '',
    this.photoUrl,
    this.notifyMe = false,
    this.phoneVerified = false,
    this.accepting = true,
    this.createdAt,
  });

  final String uid;
  final String phone; // E.164, e.g. +919876543210
  final String name;
  final String email;
  final String? photoUrl;
  final bool notifyMe;

  /// false until real SMS verification exists. The number is stored as typed.
  final bool phoneVerified;

  /// Host switch: drivers can send charging requests (default on).
  final bool accepting;
  final DateTime? createdAt;

  /// "Adithiya Natarajan" -> "Adithiya". Empty when no name yet.
  String get firstName {
    final t = name.trim();
    return t.isEmpty ? '' : t.split(RegExp(r'\s+')).first;
  }

  bool get hasName => name.trim().isNotEmpty;
  bool get hasEmail => email.trim().isNotEmpty;

  /// Drives the red "!" badge on the profile icon.
  bool get isProfileComplete => hasName && hasEmail;

  factory AppUser.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) =>
      AppUser.fromMap(doc.id, doc.data() ?? {});

  factory AppUser.fromMap(String uid, Map<String, dynamic> d) {
    return AppUser(
      uid: uid,
      phone: (d['phone'] as String?) ?? '',
      name: (d['name'] as String?) ?? '',
      email: (d['email'] as String?) ?? '',
      photoUrl: d['photoUrl'] as String?,
      notifyMe: (d['notifyMe'] as bool?) ?? false,
      phoneVerified: (d['phoneVerified'] as bool?) ?? false,
      accepting: (d['accepting'] as bool?) ?? true,
      createdAt: docDate(d['createdAt']),
    );
  }

  /// Used when the user document is first created.
  Map<String, dynamic> toNewDoc() => {
    'phone': phone,
    'name': name,
    'email': email,
    'photoUrl': photoUrl,
    'notifyMe': notifyMe,
    'phoneVerified': phoneVerified,
    'createdAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
  };

  AppUser copyWith({
    String? phone,
    String? name,
    String? email,
    String? photoUrl,
    bool? notifyMe,
    bool? phoneVerified,
  }) => AppUser(
    uid: uid,
    phone: phone ?? this.phone,
    name: name ?? this.name,
    email: email ?? this.email,
    photoUrl: photoUrl ?? this.photoUrl,
    notifyMe: notifyMe ?? this.notifyMe,
    phoneVerified: phoneVerified ?? this.phoneVerified,
    createdAt: createdAt,
  );
}
