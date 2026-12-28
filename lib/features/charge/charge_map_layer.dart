import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/features/charge/charge_models.dart';
import 'package:powerbunkhost/models/charger.dart';
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/services/routes_service.dart';
import 'package:powerbunkhost/widgets/station_pin.dart' show kPinAnchor;

/// A charger with no real position (0, 0) is not drawn.
bool isValidCharger(Charger c) => !(c.lat == 0 && c.lng == 0);

/// Everything drawn as a marker on the Charge map: my chargers, public
/// station pins, cluster bubbles, the picked place and my own dot.
/// It only builds the set. The Charge tab passes the data and the actions.
Set<Marker> buildChargeMarkers({
  required List<Charger> chargers,
  required String firstName,
  required ValueChanged<Charger> onChargerTap,
  required ValueChanged<Charger> onChargerInfoTap,
  required BitmapDescriptor? stationIcon,
  required List<StationHit> pinHits,
  // The pin for each station (selected, free now, trip stop). Null = not
  // drawn yet (icons still loading).
  required BitmapDescriptor? Function(StationHit h) iconFor,
  String? selectedStationId,
  required ValueChanged<StationHit> onStationTap,
  required List<MapCluster> clusters,
  required Map<int, BitmapDescriptor> clusterIcons,
  required ValueChanged<MapCluster> onClusterTap,
  required PickedPlace? picked,
  // Trip stops that are places, not chargers, with their numbered pin.
  List<(LatLng, BitmapDescriptor)> placeStops = const [],
  required LatLng? me,
  required BitmapDescriptor? meIcon,
  required double? heading,
}) {
  return {
    for (final Charger c in chargers)
      if (isValidCharger(c))
        Marker(
          markerId: MarkerId(c.id),
          position: LatLng(c.lat, c.lng),
          icon:
              stationIcon ??
              BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueViolet),
          infoWindow: InfoWindow(
            title: c.displayName(firstName),
            snippet: c.statusLabel,
            onTap: () => onChargerInfoTap(c),
          ),
          onTap: () => onChargerTap(c),
        ),
    for (final StationHit h in pinHits)
      if (iconFor(h) case final BitmapDescriptor icon)
        Marker(
          markerId: MarkerId('st_${h.station.id}'),
          position: LatLng(h.station.lat, h.station.lng),
          icon: icon,
          anchor: kPinAnchor,
          zIndexInt: h.station.id == selectedStationId ? 10 : 1,
          // We move the camera ourselves (to make room for the card).
          consumeTapEvents: true,
          onTap: () => onStationTap(h),
        ),
    for (final MapCluster c in clusters)
      if (clusterIcons[c.count] != null)
        Marker(
          markerId: MarkerId(
            'cl_${c.pos.latitude.toStringAsFixed(5)}_${c.pos.longitude.toStringAsFixed(5)}',
          ),
          position: c.pos,
          icon: clusterIcons[c.count]!,
          anchor: const Offset(0.5, 0.5),
          onTap: () => onClusterTap(c),
        ),
    if (picked != null && picked.chargerId == null)
      Marker(
        markerId: const MarkerId('picked'),
        position: picked.pos,
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
      ),
    for (final (int i, (LatLng pos, BitmapDescriptor icon))
        in placeStops.indexed)
      Marker(
        markerId: MarkerId('stop_$i'),
        position: pos,
        icon: icon,
        anchor: kPinAnchor,
      ),
    if (me != null && meIcon != null)
      Marker(
        markerId: const MarkerId('me'),
        position: me,
        icon: meIcon,
        flat: true,
        anchor: const Offset(0.5, 0.5),
        rotation: heading ?? 0,
        // Always on top of the charger pins, like Google's blue dot.
        zIndexInt: 20,
      ),
  };
}

/// The route line: a thin outline under a coloured line, so it stays
/// visible on every map type.
/// [drawn] is how much of it to show, 0 to 1 (it grows when it appears).
/// [others] are the routes not picked: grey lines you can tap.
Set<Polyline> buildRoutePolylines(
  RouteResult? r, {
  double drawn = 1,
  List<RouteResult> others = const [],
  ValueChanged<RouteResult>? onPick,
}) {
  if (r == null) return const {};
  final List<LatLng> points = drawn >= 1 || r.points.length < 3
      ? r.points
      : r.points.sublist(
          0,
          (r.points.length * drawn).ceil().clamp(2, r.points.length),
        );
  final Color outline = PbPalette.pick(Colors.white, const Color(0xFF0D0C0C));
  Polyline line(
    String id,
    List<LatLng> points,
    Color color,
    int width,
    int z, [
    VoidCallback? onTap,
  ]) => Polyline(
    polylineId: PolylineId(id),
    points: points,
    color: color,
    width: width,
    zIndex: z,
    jointType: JointType.round,
    startCap: Cap.roundCap,
    endCap: Cap.roundCap,
    consumeTapEvents: onTap != null,
    onTap: onTap,
  );
  return {
    for (final (int i, RouteResult o) in others.indexed) ...{
      line('other_outline_$i', o.points, outline, 8, 0, () => onPick?.call(o)),
      line('other_$i', o.points, PbColors.faint, 5, 1, () => onPick?.call(o)),
    },
    line('route_outline', points, outline, 8, 2),
    line('route', points, PbColors.blue, 5, 3),
  };
}
