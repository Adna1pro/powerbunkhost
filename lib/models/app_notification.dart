import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:powerbunkhost/models/doc_date.dart';

enum NotifType {
  completeProfile,
  chargerAdded,
  chargerApproved,
  chargerLive,
  changesNeeded,
  info,
}

/// One item in the notification drawer.
/// Lives at users/{uid}/notifications/{id}.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    this.chargerId,
    this.createdAt,
  });

  final String id;
  final NotifType type;
  final String title;
  final String body;

  /// Set for every charger notification, so a tap can open that charger.
  final String? chargerId;
  final DateTime? createdAt;

  factory AppNotification.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) =>
      AppNotification.fromMap(doc.id, doc.data() ?? {});

  factory AppNotification.fromMap(String id, Map<String, dynamic> d) {
    return AppNotification(
      id: id,
      type: NotifType.values.firstWhere(
            (t) => t.name == d['type'],
        orElse: () => NotifType.info,
      ),
      title: (d['title'] as String?) ?? '',
      body: (d['body'] as String?) ?? '',
      chargerId: d['chargerId'] as String?,
      createdAt: docDate(d['createdAt']),
    );
  }

  static Map<String, dynamic> newDoc({
    required NotifType type,
    required String title,
    required String body,
    String? chargerId,
  }) =>
      {
        'type': type.name,
        'title': title,
        'body': body,
        'chargerId': chargerId,
        'createdAt': FieldValue.serverTimestamp(),
      };
}