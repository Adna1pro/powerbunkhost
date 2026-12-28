import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:powerbunkhost/models/charger_change.dart';
import 'package:powerbunkhost/models/doc_date.dart';
import 'package:powerbunkhost/models/open_hours.dart';

enum ChargerKind { homeSocket, acCharger, portable, dcFast, evCharger }

extension ChargerKindX on ChargerKind {
  /// The words used in the auto-generated charger name.
  String get label {
    switch (this) {
      case ChargerKind.homeSocket:
        return 'Home Socket';
      case ChargerKind.acCharger:
        return 'AC Charger';
      case ChargerKind.portable:
        return 'Portable Charger';
      case ChargerKind.dcFast:
        return 'DC Fast Charger';
      case ChargerKind.evCharger:
        return 'EV Charger';
    }
  }
}

/// What the host sees, worked out from status + detailsVersion + live +
/// whether Phase 2 answers are saved. The rules decide who may change what.
enum ChargerStage {
  review,
  addDetails,
  detailsInProgress,
  finalCheck,
  verified,
  live,
  changesNeeded,
  rejected,
  suspended,
}

/// One listed charger. Lives at users/{uid}/chargers/{id}.
class Charger {
  const Charger({
    required this.id,
    required this.kind,
    required this.property,
    required this.lat,
    required this.lng,
    required this.addressTitle,
    required this.addressSubtitle,
    required this.locality,
    this.seq = 1,
    this.photoUrls = const [],
    this.customName,
    this.createdAt,
    this.status = underReview,
    this.detailsVersion = 0,
    this.live = false,
    this.hasDraft = false,
    this.note,
    this.notifiedStage,
    this.price,
    this.gunCount = 0,
    this.gunPlugs = const [],
    this.hours,
    this.pendingChange,
  });

  /// Values of the "status" field. Hosts can only move a charger to
  /// under_review; the Powerbunk team sets the others (see the rules).
  static const String underReview = 'under_review';
  static const String approved = 'approved';
  static const String needsChanges = 'needs_changes';
  static const String rejected = 'rejected';
  static const String suspended = 'suspended';

  final String id;
  final ChargerKind kind;
  final String property; // "individual" | "commercial"
  final double lat;
  final double lng;
  final String addressTitle;
  final String addressSubtitle;

  /// Neighbourhood used in the name, e.g. "Besant Nagar".
  final String locality;

  /// 1 for the first of this kind in this locality, 2 for the second...
  final int seq;
  final List<String> photoUrls;

  /// Set only if the host renames it by hand; beats the auto name.
  final String? customName;
  final DateTime? createdAt;

  /// "under_review" (default, also for chargers saved before this field
  /// existed), "approved", "needs_changes", "rejected" or "suspended".
  final String status;

  /// 2 = the Phase 2 details were submitted.
  final int detailsVersion;
  final bool live;

  /// Phase 2 answers are saved but not submitted yet.
  final bool hasDraft;

  /// The team's note (changes needed / not approved).
  final String? note;

  /// Which stage the host was last told about (so each is announced once).
  final String? notifiedStage;

  /// From the Phase 2 answers (details map). Null until submitted.
  final int? price;
  final int gunCount;

  /// Plug names from the Phase 2 guns ("CCS2", "Type 2", "3-pin").
  final List<String> gunPlugs;

  /// Opening hours from the Phase 2 details (null = not set / any time).
  final OpenHours? hours;

  /// A change the host started but has not sent yet (the "draft" field).
  /// Drivers keep seeing the current details until it is sent.
  final ChargerBasics? pendingChange;

  /// The Phase 2 details were sent at least once.
  bool get isSubmitted => detailsVersion >= 2;

  /// The team closed this charger: the rules let nobody but them reopen it.
  bool get canChange =>
      stage != ChargerStage.rejected && stage != ChargerStage.suspended;

  /// This charger with other basics, e.g. to open Phase 2 for a change.
  Charger withBasics(ChargerBasics b) => Charger(
    id: id,
    kind: b.kind,
    property: b.property,
    lat: b.lat,
    lng: b.lng,
    addressTitle: b.addressTitle,
    addressSubtitle: b.addressSubtitle,
    locality: b.locality,
    seq: seq,
    customName: customName,
    createdAt: createdAt,
    status: status,
    detailsVersion: detailsVersion,
    live: live,
  );

  /// What drivers can plug in: the guns, or a guess from the type.
  List<String> get plugs {
    if (gunPlugs.isNotEmpty) return gunPlugs;
    return switch (kind) {
      ChargerKind.homeSocket || ChargerKind.portable => const ['3-pin'],
      ChargerKind.acCharger => const ['Type 2'],
      ChargerKind.dcFast => const ['CCS2'],
      ChargerKind.evCharger => const [],
    };
  }

  /// Phase 1 review passed.
  bool get isApproved => status == approved;

  ChargerStage get stage {
    final bool done = detailsVersion >= 2;
    // Details can be added straight after listing (no waiting for review):
    // the team checks everything once, after the details are sent.
    if (status == underReview && !done) {
      return hasDraft
          ? ChargerStage.detailsInProgress
          : ChargerStage.addDetails;
    }
    if (status == approved) {
      if (!done) {
        return hasDraft
            ? ChargerStage.detailsInProgress
            : ChargerStage.addDetails;
      }
      return live ? ChargerStage.live : ChargerStage.verified;
    }
    if (status == needsChanges) return ChargerStage.changesNeeded;
    if (status == rejected) return ChargerStage.rejected;
    if (status == suspended) return ChargerStage.suspended;
    return done ? ChargerStage.finalCheck : ChargerStage.review;
  }

  /// Text shown on the badge: only where the charger is now, never the
  /// whole ladder. [statusHint] says what happens next. Display only: the stored status
  /// values are unchanged, so old data and the admin panel keep working.
  /// (H3)
  String get statusLabel => switch (stage) {
    ChargerStage.addDetails || ChargerStage.detailsInProgress =>
      'Not finished',
    ChargerStage.review || ChargerStage.finalCheck => 'In review',
    ChargerStage.verified => 'Paused',
    ChargerStage.live => 'Live',
    ChargerStage.changesNeeded => 'Needs a fix',
    ChargerStage.rejected => 'Not approved',
    ChargerStage.suspended => 'Paused',
  };

  /// One plain sentence under the badge: what it means for the host.
  String get statusHint {
    final String team = (note ?? '').trim();
    return switch (stage) {
      ChargerStage.addDetails || ChargerStage.detailsInProgress =>
        'Add the rest of the details to go live.',
      ChargerStage.review || ChargerStage.finalCheck =>
        "We're checking your details. We'll tell you when it's live.",
      ChargerStage.verified =>
        "Drivers can't see it. Turn it on again when you're ready.",
      ChargerStage.live => 'Drivers can find and request it.',
      ChargerStage.changesNeeded =>
        team.isEmpty ? 'Please check your details and send them again.' : team,
      ChargerStage.rejected =>
        team.isEmpty ? "We couldn't approve this charger." : team,
      ChargerStage.suspended =>
        team.isEmpty ? 'We paused this charger. Please contact support.' : team,
    };
  }

  /// "Adithiya's Home Socket 2 at Besant Nagar".
  /// [firstName] comes from the user's profile and may be empty.
  String displayName(String firstName) {
    final custom = customName?.trim() ?? '';
    if (custom.isNotEmpty) return custom;

    String owner = '';
    if (firstName.isNotEmpty) {
      owner = firstName.toLowerCase().endsWith('s')
          ? "$firstName' "
          : "$firstName's ";
    }
    final type = seq > 1 ? '${kind.label} $seq' : kind.label;
    final place = locality.isEmpty ? '' : ' at $locality';
    return '$owner$type$place';
  }

  factory Charger.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) =>
      Charger.fromMap(doc.id, doc.data() ?? {});

  factory Charger.fromMap(String id, Map<String, dynamic> d) {
    final Object? det = d['details'];
    final Map<String, dynamic> dm = det is Map
        ? Map<String, dynamic>.from(det)
        : const {};
    // Phase 2 keeps price and guns per charger: details.chargers[0].
    final Object? list = dm['chargers'];
    final Map<String, dynamic> c0 =
        list is List && list.isNotEmpty && list.first is Map
        ? Map<String, dynamic>.from(list.first as Map)
        : dm;
    final Object? rawPrice = c0['price'] ?? dm['price'];
    final Object? rawGuns = c0['guns'] ?? dm['guns'];
    const Map<String, String> plugNames = {
      'ccs2': 'CCS2',
      'type2': 'Type 2',
      'type1': 'Type 1',
      'chademo': 'CHAdeMO',
      'gbt': 'GB/T',
      'socket': '3-pin',
    };
    final List<String> gunPlugs = [];
    if (rawGuns is List) {
      for (final Object? g in rawGuns) {
        final String? p = g is Map ? plugNames[g['connector']] : null;
        if (p != null && !gunPlugs.contains(p)) gunPlugs.add(p);
      }
    }
    return Charger(
      id: id,
      kind: ChargerKind.values.firstWhere(
        (k) => k.name == d['kind'],
        orElse: () => ChargerKind.evCharger,
      ),
      property: (d['property'] as String?) ?? 'individual',
      lat: (d['lat'] as num?)?.toDouble() ?? 0,
      lng: (d['lng'] as num?)?.toDouble() ?? 0,
      addressTitle: (d['addressTitle'] as String?) ?? '',
      addressSubtitle: (d['addressSubtitle'] as String?) ?? '',
      locality: (d['locality'] as String?) ?? '',
      seq: (d['seq'] as num?)?.toInt() ?? 1,
      photoUrls: List<String>.from(d['photoUrls'] ?? const []),
      customName: d['customName'] as String?,
      createdAt: docDate(d['createdAt']),
      status: (d['status'] as String?) ?? underReview,
      detailsVersion: (d['detailsVersion'] as num?)?.toInt() ?? 0,
      live: d['live'] == true,
      hasDraft: d['details'] is Map && (d['details'] as Map).isNotEmpty,
      note: (d['reviewNote'] ?? d['rejectionReason']) as String?,
      notifiedStage: d['notifiedStage'] as String?,
      price: rawPrice is num ? rawPrice.toInt() : null,
      gunCount: rawGuns is List ? rawGuns.length : 0,
      gunPlugs: gunPlugs,
      hours: OpenHours.fromMap(dm['common']),
      pendingChange: ChargerBasics.fromMap(d['draft']),
    );
  }

  /// Only for creating a charger. The review fields, detailsVersion and
  /// live are never written by the app on create (the rules forbid it).
  Map<String, dynamic> toMap() => {
    'kind': kind.name,
    'property': property,
    'lat': lat,
    'lng': lng,
    'addressTitle': addressTitle,
    'addressSubtitle': addressSubtitle,
    'locality': locality,
    'seq': seq,
    'photoUrls': photoUrls,
    'customName': customName,
    'status': status,
  };
}
