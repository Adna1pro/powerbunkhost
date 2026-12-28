import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:powerbunkhost/models/charge_request.dart';
import 'package:powerbunkhost/models/doc_date.dart';
import 'package:powerbunkhost/models/vehicle.dart';

/// One charge, for Green impact: a Powerbunk request the host marked done,
/// or one the driver logged by hand (users/{uid}/sessions/{id}).
class ChargeSession {
  const ChargeSession({
    required this.id,
    required this.kwh,
    required this.cost,
    required this.name,
    required this.at,
    this.powerbunk = false,
  });

  final String id;
  final double kwh;
  final int cost; // ₹ paid
  final String name; // where
  final DateTime at;

  /// From a Powerbunk request (can't be removed here).
  final bool powerbunk;

  /// A done request with the amount and price known; kWh = ₹ / (₹/kWh).
  static ChargeSession? fromRequest(ChargeRequest r) {
    final int? amount = r.amount;
    final int? price = r.price;
    if (r.status != RequestStatus.done ||
        amount == null ||
        price == null ||
        price <= 0) {
      return null;
    }
    return ChargeSession(
      id: 'r_${r.id}',
      kwh: amount / price,
      cost: amount,
      name: r.chargerName,
      at: r.updatedAt ?? r.createdAt ?? DateTime.now(),
      powerbunk: true,
    );
  }

  static ChargeSession? tryFromDoc(DocumentSnapshot<Map<String, dynamic>> d) =>
      tryFromMap(d.id, d.data());

  static ChargeSession? tryFromMap(String id, Map<String, dynamic>? m) {
    if (m == null) return null;
    final double? kwh = (m['kwh'] as num?)?.toDouble();
    if (kwh == null || kwh <= 0) return null;
    return ChargeSession(
      id: id,
      kwh: kwh,
      cost: (m['cost'] as num?)?.round() ?? 0,
      name: (m['name'] as String?)?.trim() ?? '',
      // Pending writes have no server time yet: "just now".
      at: docDate(m['at']) ?? DateTime.now(),
    );
  }
}

/// The numbers behind Green impact. Edit here to change an assumption;
/// the screen prints them under the figures.
class ImpactRates {
  /// Petrol, Chennai, 9 Dec 2026 (dtnext.in daily price).
  static const double petrolPerLitre = 107.77;
  static const String petrolNote = 'Chennai, Dec 2026';

  /// kg CO₂ from burning a litre of petrol.
  static const double co2PerLitre = 2.31;

  /// kg CO₂ per kWh from India's grid (about; CEA average).
  static const double co2PerKwh = 0.72;

  /// kg CO₂ a grown tree takes in over a year (about).
  static const double co2PerTreeYear = 21;

  /// ₹/kWh used by the estimate when the driver has no charges yet.
  static const int typicalPricePerKwh = 15;

  /// km per kWh for the EV, km per litre for the petrol version.
  static double evKmPerKwh(VehicleType t) => switch (t) {
    VehicleType.car => 7,
    VehicleType.twoWheeler => 30,
    VehicleType.threeWheeler => 12,
    VehicleType.commercial => 5,
  };

  static double petrolKmPerLitre(VehicleType t) => switch (t) {
    VehicleType.car => 15,
    VehicleType.twoWheeler => 45,
    VehicleType.threeWheeler => 25,
    VehicleType.commercial => 12,
  };

  static String petrolWhat(VehicleType t) => switch (t) {
    VehicleType.car => 'a petrol car',
    VehicleType.twoWheeler => 'a petrol scooter',
    VehicleType.threeWheeler => 'a petrol auto',
    VehicleType.commercial => 'a petrol van',
  };
}

/// Energy, money and CO₂ for a set of charges, against petrol.
class GreenImpact {
  const GreenImpact({
    required this.sessions,
    required this.kwh,
    required this.paid,
    required this.km,
    required this.litres,
    required this.petrolCost,
    required this.co2Petrol,
    required this.co2Ev,
  });

  final int sessions;
  final double kwh;
  final double paid; // ₹ on electricity
  final double km; // driven on that energy
  final double litres; // petrol the same km would take
  final double petrolCost;
  final double co2Petrol; // kg
  final double co2Ev; // kg, from the grid

  double get saved => petrolCost - paid;
  double get co2Saved => co2Petrol - co2Ev;
  double get trees => co2Saved / ImpactRates.co2PerTreeYear;

  static GreenImpact _from(int n, double kwh, double paid, VehicleType t) {
    final double km = kwh * ImpactRates.evKmPerKwh(t);
    final double l = km / ImpactRates.petrolKmPerLitre(t);
    return GreenImpact(
      sessions: n,
      kwh: kwh,
      paid: paid,
      km: km,
      litres: l,
      petrolCost: l * ImpactRates.petrolPerLitre,
      co2Petrol: l * ImpactRates.co2PerLitre,
      co2Ev: kwh * ImpactRates.co2PerKwh,
    );
  }

  factory GreenImpact.of(List<ChargeSession> list, VehicleType t) {
    double kwh = 0, paid = 0;
    for (final ChargeSession s in list) {
      kwh += s.kwh;
      paid += s.cost;
    }
    return _from(list.length, kwh, paid, t);
  }

  /// What driving [km] would save, at [pricePerKwh].
  factory GreenImpact.estimate(double km, VehicleType t, double pricePerKwh) {
    final double kwh = km / ImpactRates.evKmPerKwh(t);
    return _from(0, kwh, kwh * pricePerKwh, t);
  }
}
