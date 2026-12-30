// ignore_for_file: depend_on_referenced_packages
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformViewCreatedCallback;
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:powerbunkhost/features/charge/station_callout.dart';

import 'dart:async';

/// Google Maps for tests: keeps the camera, draws the markers where the real
/// map would, and jumps instead of animating.
class FakeMap extends GoogleMapsFlutterPlatform {
  CameraPosition cam = const CameraPosition(target: LatLng(0, 0));
  EdgeInsets pad = EdgeInsets.zero;
  Size size = Size.zero;
  final List<CameraUpdate> moves = [];
  final ValueNotifier<Map<MarkerId, Marker>> markers = ValueNotifier({});
  final StreamController<MapEvent<Object?>> _events =
      StreamController.broadcast();

  Offset get _centre => Offset(
    size.width / 2,
    pad.top + (size.height - pad.top - pad.bottom) / 2,
  );
  Offset at(LatLng p) => mapScreenOf(p, cam, _centre);

  void _move(CameraUpdate u) {
    moves.add(u);
    double zoomFor(LatLngBounds b, double padding) {
      final double lng = b.northeast.longitude - b.southwest.longitude;
      return math.log((size.width - 2 * padding) / 256 * 360 / lng) / math.ln2;
    }

    cam = switch (u) {
      CameraUpdateNewCameraPosition() => u.cameraPosition,
      CameraUpdateNewLatLngZoom() => CameraPosition(
        target: u.latLng,
        zoom: u.zoom,
      ),
      CameraUpdateNewLatLngBounds() => CameraPosition(
        target: LatLng(
          (u.bounds.northeast.latitude + u.bounds.southwest.latitude) / 2,
          (u.bounds.northeast.longitude + u.bounds.southwest.longitude) / 2,
        ),
        zoom: zoomFor(u.bounds, u.padding),
      ),
      _ => cam,
    };
    _events
      ..add(CameraMoveEvent(0, cam))
      ..add(CameraIdleEvent(0));
    markers.value = {...markers.value};
  }

  @override
  Future<void> init(int mapId) async {}
  @override
  Future<void> updateMapConfiguration(
    MapConfiguration configuration, {
    required int mapId,
  }) async => pad = configuration.padding ?? pad;
  @override
  Future<void> updateMarkers(MarkerUpdates u, {required int mapId}) async {
    markers.value = {
      ...markers.value,
      for (final Marker m in {...u.markersToAdd, ...u.markersToChange})
        m.markerId: m,
    }..removeWhere((id, _) => u.markerIdsToRemove.contains(id));
  }

  @override
  Future<void> updatePolygons(PolygonUpdates u, {required int mapId}) async {}
  @override
  Future<void> updateCircles(CircleUpdates u, {required int mapId}) async {}
  @override
  Future<void> updateHeatmaps(HeatmapUpdates u, {required int mapId}) async {}
  @override
  Future<void> updateGroundOverlays(
    GroundOverlayUpdates u, {
    required int mapId,
  }) async {}
  @override
  Future<void> updateClusterManagers(
    ClusterManagerUpdates u, {
    required int mapId,
  }) async {}
  @override
  Future<void> updateTileOverlays({
    required Set<TileOverlay> newTileOverlays,
    required int mapId,
  }) async {}
  @override
  Future<void> updatePolylines(PolylineUpdates u, {required int mapId}) async {}
  @override
  Future<void> animateCameraWithConfiguration(
    CameraUpdate cameraUpdate,
    CameraUpdateAnimationConfiguration configuration, {
    required int mapId,
  }) async => _move(cameraUpdate);
  @override
  Future<void> animateCamera(CameraUpdate u, {required int mapId}) async =>
      _move(u);
  @override
  Future<void> moveCamera(CameraUpdate u, {required int mapId}) async =>
      _move(u);

  @override
  Future<LatLngBounds> getVisibleRegion({required int mapId}) async {
    final double dLng = 360 * size.width / 256 / math.pow(2, cam.zoom) / 2;
    final double dLat = dLng * (size.height - pad.vertical) / size.width;
    return LatLngBounds(
      southwest: LatLng(
        cam.target.latitude - dLat,
        cam.target.longitude - dLng,
      ),
      northeast: LatLng(
        cam.target.latitude + dLat,
        cam.target.longitude + dLng,
      ),
    );
  }

  /// A few pixels off, so the app's correction is tested too.
  static const Offset off = Offset(3, -4);
  @override
  Future<ScreenCoordinate> getScreenCoordinate(
    LatLng p, {
    required int mapId,
  }) async {
    final Offset o = (at(p) + off) * ratio;
    return ScreenCoordinate(x: o.dx.round(), y: o.dy.round());
  }

  double ratio = 1;

  Stream<T> _on<T>() => _events.stream.where((e) => e is T).cast<T>();
  @override
  Stream<CameraMoveStartedEvent> onCameraMoveStarted({required int mapId}) =>
      _on();
  @override
  Stream<CameraMoveEvent> onCameraMove({required int mapId}) => _on();
  @override
  Stream<CameraIdleEvent> onCameraIdle({required int mapId}) => _on();
  @override
  Stream<MarkerTapEvent> onMarkerTap({required int mapId}) => _on();
  @override
  Stream<InfoWindowTapEvent> onInfoWindowTap({required int mapId}) => _on();
  @override
  Stream<MarkerDragStartEvent> onMarkerDragStart({required int mapId}) => _on();
  @override
  Stream<MarkerDragEvent> onMarkerDrag({required int mapId}) => _on();
  @override
  Stream<MarkerDragEndEvent> onMarkerDragEnd({required int mapId}) => _on();
  @override
  Stream<PolylineTapEvent> onPolylineTap({required int mapId}) => _on();
  @override
  Stream<PolygonTapEvent> onPolygonTap({required int mapId}) => _on();
  @override
  Stream<CircleTapEvent> onCircleTap({required int mapId}) => _on();
  @override
  Stream<PointOfInterestTapEvent> onPointOfInterestTap({required int mapId}) =>
      _on();
  @override
  Stream<MapTapEvent> onTap({required int mapId}) => _on();
  @override
  Stream<MapLongPressEvent> onLongPress({required int mapId}) => _on();
  @override
  Stream<ClusterTapEvent> onClusterTap({required int mapId}) => _on();
  @override
  Stream<GroundOverlayTapEvent> onGroundOverlayTap({required int mapId}) =>
      _on();
  @override
  void dispose({required int mapId}) {}

  @override
  Widget buildViewWithConfiguration(
    int creationId,
    PlatformViewCreatedCallback onPlatformViewCreated, {
    required MapWidgetConfiguration widgetConfiguration,
    MapConfiguration mapConfiguration = const MapConfiguration(),
    MapObjects mapObjects = const MapObjects(),
  }) {
    pad = mapConfiguration.padding ?? pad;
    return _FakeMapView(this, () {
      cam = widgetConfiguration.initialCameraPosition;
      markers.value = {
        for (final Marker m in mapObjects.markers) m.markerId: m,
      };
      onPlatformViewCreated(0);
    });
  }
}

class _FakeMapView extends StatefulWidget {
  const _FakeMapView(this.map, this.onReady);

  final FakeMap map;
  final VoidCallback onReady;

  @override
  State<_FakeMapView> createState() => _FakeMapViewState();
}

class _FakeMapViewState extends State<_FakeMapView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.onReady());
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final FakeMap map = widget.map..size = box.biggest;
      final bool dark = Theme.of(context).brightness == Brightness.dark;
      return ColoredBox(
        color: dark ? const Color(0xFF1D1D21) : const Color(0xFFECEDEA),
        child: ValueListenableBuilder(
          valueListenable: map.markers,
          builder: (_, all, __) => Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              for (final Marker m in all.values)
                if (m.icon case final BytesMapBitmap b)
                  Positioned(
                    left: map.at(m.position).dx + FakeMap.off.dx,
                    top: map.at(m.position).dy + FakeMap.off.dy,
                    child: FractionalTranslation(
                      translation: Offset(-m.anchor.dx, -m.anchor.dy),
                      child: Image.memory(
                        b.byteData,
                        width: b.width,
                        height: b.height,
                        scale: b.imagePixelRatio,
                      ),
                    ),
                  ),
            ],
          ),
        ),
      );
    },
  );
}
