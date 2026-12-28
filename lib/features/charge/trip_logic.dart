import 'dart:math' as math;

import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:powerbunkhost/features/charge/charge_models.dart';
import 'package:powerbunkhost/models/station.dart';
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

  /// The same without the travel time, for when the route cards show it:
  /// "Arrive 6:40 PM" with "12 km".
  factory TripEta.arrival(RouteResult r, DateTime now) => TripEta(
    'Arrive ${_clock(now.add(Duration(seconds: r.seconds)), now)}',
    r.distanceLabel,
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

/// Which route to show first: the fastest one that has chargers on the way,
/// or simply the fastest. [chargers] = how many each has, fastest first.
int firstRoute(List<int> chargers) {
  final int i = chargers.indexWhere((n) => n > 0);
  return i < 0 ? 0 : i;
}

/// Kilometres between two points. Flat-earth maths: fine up to a city size.
double _kmBetween(LatLng a, LatLng b) {
  final double dy = (a.latitude - b.latitude) * 111.32;
  final double dx =
      (a.longitude - b.longitude) *
      111.32 *
      math.cos(a.latitude * math.pi / 180);
  return math.sqrt(dx * dx + dy * dy);
}

/// Points of a line at least [step] km apart, each with how far along it is.
List<(LatLng, double)> _samples(List<LatLng> line, double step) {
  if (line.isEmpty) return const [];
  final List<(LatLng, double)> out = [(line.first, 0)];
  double km = 0;
  for (int i = 1; i < line.length; i++) {
    km += _kmBetween(line[i - 1], line[i]);
    if (km - out.last.$2 >= step || i == line.length - 1) {
      out.add((line[i], km));
    }
  }
  return out;
}

/// The stations within [within] km of a route, in driving order. `km` is how
/// far along the route each one is, `detourKm` how far off it.
List<NearItem> chargersAlong(
  List<LatLng> line,
  Iterable<Station> stations, {
  double within = 2,
}) {
  if (line.length < 2) return const [];
  final List<(LatLng, double)> points = _samples(line, 0.3);
  double minLat = 90, maxLat = -90, minLng = 180, maxLng = -180;
  for (final (LatLng p, double _) in points) {
    minLat = math.min(minLat, p.latitude);
    maxLat = math.max(maxLat, p.latitude);
    minLng = math.min(minLng, p.longitude);
    maxLng = math.max(maxLng, p.longitude);
  }
  final double pad = within / 100;
  final List<NearItem> out = [];
  for (final Station s in stations) {
    if (s.lat < minLat - pad || s.lat > maxLat + pad) continue;
    if (s.lng < minLng - pad || s.lng > maxLng + pad) continue;
    final LatLng at = LatLng(s.lat, s.lng);
    double best = double.infinity, along = 0, skipTo = 0;
    for (final (LatLng p, double km) in points) {
      // From far away, the next few points can't be close enough yet.
      if (km < skipTo) continue;
      final double d = _kmBetween(at, p);
      if (d < best) {
        best = d;
        along = km;
      }
      skipTo = km + (d - within) * 0.95;
    }
    if (best <= within) {
      out.add(NearItem(along, hit: StationHit(s, along), detourKm: best));
    }
  }
  return out..sort((a, b) => a.km.compareTo(b.km));
}

/// How close to the destination a charger counts as "at destination" and not
/// "on the way": 5 km, or less on a short trip.
double destinationKm(double tripKm) => math.min(5, tripKm * 0.2);

/// The point where [road] is furthest from the [others]: driving through it
/// means driving this road. Null when they are practically the same.
({LatLng pos, double km})? pointOnlyOn(
  List<LatLng> road,
  List<List<LatLng>> others,
) {
  if (road.length < 2 || others.isEmpty) return null;
  final double length = _samples(road, double.infinity).last.$2;
  final List<LatLng> rest = [
    for (final List<LatLng> o in others)
      for (final (LatLng p, double _) in _samples(o, length / 300)) p,
  ];
  ({LatLng pos, double km})? best;
  double far = 0.3;
  for (final (LatLng p, double km) in _samples(road, length / 100)) {
    double near = double.infinity;
    for (final LatLng o in rest) {
      near = math.min(near, _kmBetween(p, o));
    }
    if (near > far) {
      far = near;
      best = (pos: p, km: km);
    }
  }
  return best;
}

/// Before which stop a trip passes the point [passKm] along [road]. Null
/// when a stop is more than 3 km off that road: then the driver has left it,
/// and forcing them back would only be a detour.
int? passBefore(List<LatLng> road, double passKm, List<LatLng> stops) {
  final List<(LatLng, double)> points = _samples(road, 0.3);
  int? at;
  for (int i = 0; i < stops.length; i++) {
    double best = double.infinity, along = 0;
    for (final (LatLng p, double km) in points) {
      final double d = _kmBetween(stops[i], p);
      if (d < best) {
        best = d;
        along = km;
      }
    }
    if (best > 3) return null;
    if (at == null && along > passKm) at = i;
  }
  return at ?? stops.length;
}
