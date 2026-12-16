import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:powerbunkhost/models/charger.dart';
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/services/places_service.dart';

/// How the camera follows me.
/// free = I move the map myself, centered = stay on my dot,
/// heading = stay on my dot and turn the map with the phone.
enum FollowMode { free, centered, heading }

/// One row in the search drop-down: either one of my chargers or a Google place.
class SearchHit {
  const SearchHit({
    required this.title,
    required this.subtitle,
    this.charger,
    this.place,
    this.station,
    this.distance,
  });

  final String title;
  final String subtitle;
  final Charger? charger;
  final PlaceSuggestion? place;

  /// A public or Powerbunk charger matched by name, operator or area.
  final Station? station;

  /// e.g. "2.4 km" (station hits).
  final String? distance;
}

/// The "understood" first row of search, e.g. "Fast chargers near Adyar".
class SmartRow {
  const SmartRow(this.title, this.subtitle, {this.route = false});

  final String title;
  final String subtitle;
  final bool route;
}

/// The place or charger the host chose from search (shown in a card).
class PickedPlace {
  const PickedPlace({
    required this.title,
    required this.subtitle,
    required this.pos,
    this.chargerId,
  });

  final String title;
  final String subtitle;
  final LatLng pos;
  final String? chargerId;
}

/// One row of the "Chargers nearby" list: my charger OR a public station.
class NearItem {
  const NearItem(this.km, {this.charger, this.hit, this.detourKm});

  final double km;

  /// Route list only: how far the charger is off the route, in km. (T1)
  final double? detourKm;
  final Charger? charger;
  final StationHit? hit;
}

/// A bubble that stands for [count] stations close together.
class MapCluster {
  const MapCluster(this.pos, this.count);

  final LatLng pos;
  final int count;
}

String fmtKm(double km) {
  if (km < 1) return '${(km * 1000).round()} m';
  if (km < 10) return '${km.toStringAsFixed(1)} km';
  return '${km.round()} km';
}

/// A point of a trip: "Your location" (pos == null) or a place / charger.
class TripPoint {
  const TripPoint.me() : label = 'Your location', pos = null, stationId = null;
  const TripPoint(this.label, LatLng this.pos, {this.stationId});

  final String label;
  final LatLng? pos;

  /// Set when the point is a charger (so its pin and list row match).
  final String? stationId;

  bool get isMe => pos == null;
}
