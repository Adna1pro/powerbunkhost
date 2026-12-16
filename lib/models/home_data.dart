import 'package:powerbunkhost/models/charge_request.dart';
import 'package:powerbunkhost/models/charger.dart';

/// Everything the Host / Charge / Support tabs need.
/// Built once in DashboardScreen from the live Firestore streams.
class HomeData {
  const HomeData({
    required this.chargers,
    required this.loading,
    required this.hasError,
    required this.firstName,
    required this.profileIncomplete,
    required this.notifCount,
    this.requests = const [],
    this.accepting = true,
  });

  final List<Charger> chargers;
  final bool loading;
  final bool hasError;
  final String firstName;
  final bool profileIncomplete;
  final int notifCount;

  /// Requests drivers sent to this host's chargers, newest first.
  final List<ChargeRequest> requests;

  /// Host switch "Accepting requests".
  final bool accepting;

  /// Waiting for an answer, or accepted and not yet done.
  List<ChargeRequest> get openRequests =>
      requests.where((r) => r.isOpen).toList();

  /// Chargers with a driver right now (an accepted request).
  Set<String> get busyIds => {
        for (final ChargeRequest r in requests)
          if (r.status == RequestStatus.accepted && r.isOpen) r.chargerId,
      };

  bool get isEmpty => !loading && !hasError && chargers.isEmpty;
  int get approvedCount => chargers.where((c) => c.isApproved).length;
  int get reviewCount => chargers.length - approvedCount;

  /// "9+" style label for the bell badge; null = no badge.
  String? get bellLabel =>
      notifCount == 0 ? null : (notifCount > 9 ? '9+' : '$notifCount');
}
