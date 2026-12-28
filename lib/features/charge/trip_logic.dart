import 'dart:math' as math;

import 'package:powerbunkhost/features/charge/charge_models.dart';
import 'package:powerbunkhost/services/routes_service.dart';

/// What the drawer says about a trip: the travel time, big, and under it
/// when you get there. The place names are in the trip panel, not here.
class TripEta {
  const TripEta(this.title, this.detail);

  /// "32 min" with "Arrive 6:40 PM · 12 km".
  factory TripEta.of(RouteResult r, DateTime now) => TripEta(
    r.durationLabel,
    'Arrive ${_clock(now.add(Duration(seconds: r.seconds)), now)}'
    ' · ${r.distanceLabel}',
  );

  static const TripEta waiting = TripEta('Finding route…', null);
  static const TripEta noLocation = TripEta(
    'Location is off',
    'Turn it on for travel time',
  );
  static const TripEta failed = TripEta(
    'No travel time',
    'Start opens Google Maps',
  );

  final String title;
  final String? detail;

  static const List<String> _days = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  /// "6:40 PM", or "Tue 1:10 AM" when that is not today.
  static String _clock(DateTime at, DateTime now) {
    final int h = at.hour % 12 == 0 ? 12 : at.hour % 12;
    final String time =
        '$h:${at.minute.toString().padLeft(2, '0')} ${at.hour < 12 ? 'AM' : 'PM'}';
    return at.day == now.day && at.month == now.month
        ? time
        : '${_days[at.weekday - 1]} $time';
  }
}

/// Moves one point of a trip (start, stops, destination, in that order).
/// [to] is its place in the finished list. Whatever ends up first is the
/// new start, and whatever ends up last is the new destination.
List<TripPoint> moveTripPoint(List<TripPoint> points, int from, int to) {
  final List<TripPoint> out = [...points];
  out.insert(to, out.removeAt(from));
  return out;
}

/// Adds [stop] where it comes on the drive, without touching the order of
/// the stops already there (the driver may have dragged them).
/// [rank] = how far along the route a point is; unknown = infinity.
List<TripPoint> insertStop(
  List<TripPoint> stops,
  TripPoint stop,
  double Function(TripPoint p) rank,
) {
  final double r = rank(stop);
  final int at = stops.indexWhere((s) => rank(s) > r);
  return [...stops]..insert(at < 0 ? stops.length : at, stop);
}

/// How far around me the home map reaches: [baseKm], or further when that
/// is what it takes to show [want] chargers.
/// [nearestKm] = distances to the chargers, nearest first.
double homeRadiusKm(
  List<double> nearestKm, {
  double baseKm = 5,
  int want = 5,
  double maxKm = 1000,
}) {
  if (nearestKm.isEmpty) return baseKm;
  final double last = nearestKm[math.min(want, nearestKm.length) - 1];
  return (last * 1.1).clamp(baseKm, maxKm).toDouble();
}
