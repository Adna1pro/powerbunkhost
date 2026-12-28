import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:powerbunkhost/models/doc_date.dart';

enum RequestStatus { pending, accepted, declined, cancelled, done }

/// A driver asking a host to charge at their charger. requests/{id}.
/// Payments are off in v1: the driver pays the host at the charger, and
/// the host notes the amount when marking it done (for their earnings).
class ChargeRequest {
  const ChargeRequest({
    required this.id,
    required this.status,
    required this.driverUid,
    required this.driverName,
    required this.driverPhone,
    required this.hostUid,
    required this.chargerId,
    required this.chargerName,
    required this.lat,
    required this.lng,
    required this.vehicle,
    required this.plugs,
    required this.etaMin,
    required this.note,
    this.price,
    this.hostPhone,
    this.amount,
    this.createdAt,
    this.updatedAt,
  });

  /// A pending request older than this is shown as expired.
  static const Duration expiresAfter = Duration(minutes: 30);

  final String id;
  final RequestStatus status;
  final String driverUid;
  final String driverName;
  final String driverPhone;
  final String hostUid;
  final String chargerId;
  final String chargerName;
  final double lat;
  final double lng;
  final String vehicle; // "Tata Nexon EV", or '' when not given
  final List<String> plugs;
  final int etaMin; // 0 = on the way now
  final String note;
  final int? price; // ₹/kWh shown when sent
  final String? hostPhone; // set when the host accepts
  final int? amount; // ₹ the host noted when done
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isExpired =>
      status == RequestStatus.pending &&
      createdAt != null &&
      DateTime.now().difference(createdAt!) > expiresAfter;

  /// Accepted long ago and never marked done: no longer blocks the charger.
  bool get isStale =>
      status == RequestStatus.accepted &&
      DateTime.now().difference(updatedAt ?? createdAt ?? DateTime.now()) >
          const Duration(hours: 6);

  /// Waiting for the host or accepted: the driver is still on it.
  bool get isOpen =>
      !isExpired &&
      !isStale &&
      (status == RequestStatus.pending || status == RequestStatus.accepted);

  String get statusLabel {
    if (isExpired) return 'No reply';
    return switch (status) {
      RequestStatus.pending => 'Waiting for host',
      RequestStatus.accepted => 'Accepted',
      RequestStatus.declined => 'Declined',
      RequestStatus.cancelled => 'Cancelled',
      RequestStatus.done => 'Done',
    };
  }

  String get etaLabel => etaMin <= 0 ? 'On the way now' : 'In $etaMin min';

  static ChargeRequest? tryFromDoc(DocumentSnapshot<Map<String, dynamic>> d) =>
      tryFromMap(d.id, d.data());

  static ChargeRequest? tryFromMap(String id, Map<String, dynamic>? m) {
    if (m == null) return null;
    return ChargeRequest(
      id: id,
      status: RequestStatus.values.firstWhere(
        (s) => s.name == m['status'],
        orElse: () => RequestStatus.pending,
      ),
      driverUid: (m['driverUid'] as String?) ?? '',
      driverName: (m['driverName'] as String?) ?? '',
      driverPhone: (m['driverPhone'] as String?) ?? '',
      hostUid: (m['hostUid'] as String?) ?? '',
      chargerId: (m['chargerId'] as String?) ?? '',
      chargerName: (m['chargerName'] as String?) ?? 'Charger',
      lat: (m['lat'] as num?)?.toDouble() ?? 0,
      lng: (m['lng'] as num?)?.toDouble() ?? 0,
      vehicle: (m['vehicle'] as String?) ?? '',
      plugs: [
        for (final Object? p in (m['plugs'] as List?) ?? const [])
          if (p is String) p,
      ],
      etaMin: (m['etaMin'] as num?)?.toInt() ?? 0,
      note: (m['note'] as String?) ?? '',
      price: (m['price'] as num?)?.toInt(),
      hostPhone: m['hostPhone'] as String?,
      amount: (m['amount'] as num?)?.toInt(),
      // Pending writes have no server time yet: treat as "just now".
      createdAt: docDate(m['createdAt']) ?? DateTime.now(),
      updatedAt: docDate(m['updatedAt']),
    );
  }
}
