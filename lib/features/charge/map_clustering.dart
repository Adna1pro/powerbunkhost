import 'dart:math' as math;

import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:powerbunkhost/features/charge/charge_models.dart';
import 'package:powerbunkhost/models/station.dart';

/// How big a cluster bubble is drawn, in screen points (radius, ring
/// included). Bigger numbers get a slightly bigger bubble so the full
/// count always fits. The icon painter and the clustering both use this,
/// so the overlap check matches what is really drawn.
double clusterBubbleRadius(int count) {
  if (count < 10) return 18;
  if (count < 100) return 21;
  if (count < 1000) return 25;
  if (count < 10000) return 29;
  return 33;
}

/// A single station pin is about 40 points wide.
const double _pinRadius = 18;

/// Space kept between two bubbles so they never touch.
const double _gap = 6;

/// Stations closer than this (in screen points) start in the same bubble.
const double _groupRadius = 56;

/// The result of [clusterStations]: the bubbles, and the ids of every
/// station that sits inside one (those are not drawn as pins).
class ClusterResult {
  const ClusterResult(this.clusters, this.memberIds);

  final List<MapCluster> clusters;
  final Set<String> memberIds;
}

/// Groups stations into bubbles for the map at [zoom].
///
/// It works in screen points (Web Mercator, 256 points per tile), in two
/// passes:
/// 1. Group: each station takes every free station within [_groupRadius].
/// 2. Merge: any two groups whose drawn circles would overlap (or a lone
///    pin that would sit under a bubble) are merged into one, again and
///    again, until nothing overlaps. Zooming out therefore always ends in
///    fewer, bigger bubbles instead of a pile of touching circles.
ClusterResult clusterStations(List<StationHit> hits, double zoom) {
  if (hits.length < 2) return const ClusterResult([], {});
  final double world = 256 * math.pow(2, zoom).toDouble();

  // Same order every time, so bubbles don't jump around while panning.
  final List<StationHit> sorted = [...hits]
    ..sort((a, b) => a.station.id.compareTo(b.station.id));

  final List<_Group> groups = [];
  final Map<String, List<int>> grid = {};
  final List<math.Point<double>> px = [
    for (final StationHit h in sorted) _project(h.station.lat, h.station.lng, world),
  ];
  for (int i = 0; i < px.length; i++) {
    (grid[_cell(px[i], _groupRadius)] ??= []).add(i);
  }

  // Pass 1: group close stations.
  final List<bool> taken = List<bool>.filled(px.length, false);
  for (int i = 0; i < px.length; i++) {
    if (taken[i]) continue;
    taken[i] = true;
    final _Group g = _Group(px[i])..add(sorted[i].station.id, px[i]);
    final int cx = (px[i].x / _groupRadius).floor();
    final int cy = (px[i].y / _groupRadius).floor();
    for (int dx = -1; dx <= 1; dx++) {
      for (int dy = -1; dy <= 1; dy++) {
        for (final int j in grid['${cx + dx}_${cy + dy}'] ?? const <int>[]) {
          if (taken[j]) continue;
          if (px[i].distanceTo(px[j]) <= _groupRadius) {
            taken[j] = true;
            g.add(sorted[j].station.id, px[j]);
          }
        }
      }
    }
    groups.add(g);
  }

  // Pass 2: merge groups whose circles overlap, until none do.
  List<_Group> live = groups;
  bool merged = true;
  while (merged && live.length > 1) {
    merged = false;
    // Cells as wide as the biggest possible overlap distance, so only
    // neighbouring cells need checking.
    final double cellSize = 2 * clusterBubbleRadius(hits.length) + _gap;
    final Map<String, List<int>> g2 = {};
    for (int i = 0; i < live.length; i++) {
      (g2[_cell(live[i].centre, cellSize)] ??= []).add(i);
    }
    final List<bool> gone = List<bool>.filled(live.length, false);
    for (int i = 0; i < live.length; i++) {
      if (gone[i]) continue;
      final _Group a = live[i];
      final int cx = (a.centre.x / cellSize).floor();
      final int cy = (a.centre.y / cellSize).floor();
      for (int dx = -1; dx <= 1; dx++) {
        for (int dy = -1; dy <= 1; dy++) {
          for (final int j in g2['${cx + dx}_${cy + dy}'] ?? const <int>[]) {
            if (j == i || gone[j]) continue;
            final _Group b = live[j];
            if (a.centre.distanceTo(b.centre) < a.radius + b.radius + _gap) {
              a.absorb(b);
              gone[j] = true;
              merged = true;
            }
          }
        }
      }
    }
    live = [
      for (int i = 0; i < live.length; i++)
        if (!gone[i]) live[i],
    ];
  }

  final List<MapCluster> out = [];
  final Set<String> ids = {};
  for (final _Group g in live) {
    if (g.ids.length < 2) continue; // a lone station stays a normal pin
    ids.addAll(g.ids);
    out.add(MapCluster(_unproject(g.centre, world), g.ids.length));
  }
  return ClusterResult(out, ids);
}

class _Group {
  _Group(this.centre);

  math.Point<double> centre;
  final List<String> ids = [];
  double _sx = 0, _sy = 0;

  double get radius =>
      ids.length < 2 ? _pinRadius : clusterBubbleRadius(ids.length);

  void add(String id, math.Point<double> p) {
    ids.add(id);
    _sx += p.x;
    _sy += p.y;
    centre = math.Point(_sx / ids.length, _sy / ids.length);
  }

  void absorb(_Group o) {
    ids.addAll(o.ids);
    _sx += o._sx;
    _sy += o._sy;
    centre = math.Point(_sx / ids.length, _sy / ids.length);
  }
}

String _cell(math.Point<double> p, double size) =>
    '${(p.x / size).floor()}_${(p.y / size).floor()}';

/// Lat/lng to Web Mercator screen points at this zoom.
math.Point<double> _project(double lat, double lng, double world) {
  final double s = math.sin(lat.clamp(-85.0, 85.0) * math.pi / 180);
  return math.Point(
    (lng + 180) / 360 * world,
    (0.5 - math.log((1 + s) / (1 - s)) / (4 * math.pi)) * world,
  );
}

LatLng _unproject(math.Point<double> p, double world) {
  final double n = math.pi - 2 * math.pi * p.y / world;
  return LatLng(
    180 / math.pi * math.atan(0.5 * (math.exp(n) - math.exp(-n))),
    p.x / world * 360 - 180,
  );
}
