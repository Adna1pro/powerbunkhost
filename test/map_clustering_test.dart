import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:powerbunkhost/features/charge/charge_models.dart';
import 'package:powerbunkhost/features/charge/map_clustering.dart';
import 'package:powerbunkhost/models/station.dart';

StationHit _hit(String id, double lat, double lng) => StationHit(
  Station(
    id: id,
    name: id,
    address: '',
    lat: lat,
    lng: lng,
    connectors: const [],
    ports: 1,
    kwPerPort: const [],
    kwMax: null,
    operator: null,
    source: 'test',
    otherNames: const [],
  ),
  0,
);

/// Distance between two bubbles on screen, in points, at [zoom].
double _screenDist(LatLng a, LatLng b, double zoom) {
  final double world = 256 * math.pow(2, zoom).toDouble();
  math.Point<double> p(LatLng l) {
    final double s = math.sin(l.latitude * math.pi / 180);
    return math.Point(
      (l.longitude + 180) / 360 * world,
      (0.5 - math.log((1 + s) / (1 - s)) / (4 * math.pi)) * world,
    );
  }

  return p(a).distanceTo(p(b));
}

void main() {
  // A grid of stations across Tamil Nadu, roughly 2 km apart.
  final List<StationHit> hits = [
    for (int i = 0; i < 60; i++)
      for (int j = 0; j < 60; j++)
        _hit('s_${i}_$j', 10 + i * 0.02, 78 + j * 0.02),
  ];

  for (final double zoom in [5.0, 7.0, 9.0, 11.0, 12.5]) {
    test('no two bubbles overlap at zoom $zoom', () {
      final ClusterResult r = clusterStations(hits, zoom);
      final List<MapCluster> cs = r.clusters;
      for (int a = 0; a < cs.length; a++) {
        for (int b = a + 1; b < cs.length; b++) {
          final double need =
              clusterBubbleRadius(cs[a].count) +
              clusterBubbleRadius(cs[b].count);
          expect(
            _screenDist(cs[a].pos, cs[b].pos, zoom),
            greaterThanOrEqualTo(need),
          );
        }
      }
      // Every station is counted exactly once.
      final int total = cs.fold(0, (s, c) => s + c.count);
      expect(total, r.memberIds.length);
      expect(total, lessThanOrEqualTo(hits.length));
    });
  }

  test('zoomed far out, the whole area becomes one bubble', () {
    final ClusterResult r = clusterStations(hits, 5);
    expect(r.clusters.length, 1);
    expect(r.clusters.single.count, hits.length);
  });

  test('fewer bubbles as you zoom out', () {
    int at(double z) => clusterStations(hits, z).clusters.length;
    expect(at(7), lessThanOrEqualTo(at(9)));
    expect(at(9), lessThanOrEqualTo(at(11)));
  });

  test('two stations far apart stay as pins', () {
    final ClusterResult r = clusterStations([
      _hit('a', 13.0, 80.0),
      _hit('b', 13.0, 80.5),
    ], 12);
    expect(r.clusters, isEmpty);
    expect(r.memberIds, isEmpty);
  });
}
