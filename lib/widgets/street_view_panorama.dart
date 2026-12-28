import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;

/// Google's own Street View, shown inside the app.
///
/// google_maps_flutter has no Street View, so this shows the native Google
/// view through a "platform view": Flutter leaves a hole in the screen and
/// Android or iOS draws in it. The native halves are StreetViewPlatformView.kt
/// and StreetViewPlatformView.swift.
///
/// Each time this widget is created counts as one Street View load on the
/// Google bill, so build it only when the user asks for it.
class StreetViewPanorama extends StatefulWidget {
  const StreetViewPanorama({
    super.key,
    required this.position,
    required this.onResult,
  });

  final LatLng position;

  /// true = a street photo is showing, false = none was found.
  final ValueChanged<bool> onResult;

  static const String viewType = 'powerbunk/street_view';

  /// Only the phone apps have the native view.
  static bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  State<StreetViewPanorama> createState() => _StreetViewPanoramaState();
}

class _StreetViewPanoramaState extends State<StreetViewPanorama> {
  // All drags belong to the photo.
  static final Set<Factory<OneSequenceGestureRecognizer>> _gestures = {
    const Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
  };

  MethodChannel? _channel;

  /// The native side tells us on this channel what it found.
  void _listen(int id) {
    _channel = MethodChannel('${StreetViewPanorama.viewType}_$id')
      ..setMethodCallHandler((call) async {
        if (!mounted) return;
        if (call.method == 'found') widget.onResult(true);
        if (call.method == 'notFound') widget.onResult(false);
      })
      // Search only now, so the answer cannot arrive before we listen.
      ..invokeMethod<void>('start');
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, double> params = {
      'lat': widget.position.latitude,
      'lng': widget.position.longitude,
    };
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return UiKitView(
        viewType: StreetViewPanorama.viewType,
        creationParams: params,
        creationParamsCodec: const StandardMessageCodec(),
        gestureRecognizers: _gestures,
        onPlatformViewCreated: _listen,
      );
    }
    final TextDirection direction = Directionality.of(context);
    return PlatformViewLink(
      viewType: StreetViewPanorama.viewType,
      surfaceFactory: (context, controller) => AndroidViewSurface(
        controller: controller as AndroidViewController,
        gestureRecognizers: _gestures,
        hitTestBehavior: PlatformViewHitTestBehavior.opaque,
      ),
      // Street View draws on its own surface, which needs "hybrid
      // composition" (the "expensive" view) to show up reliably.
      onCreatePlatformView: (p) =>
          PlatformViewsService.initExpensiveAndroidView(
              id: p.id,
              viewType: StreetViewPanorama.viewType,
              layoutDirection: direction,
              creationParams: params,
              creationParamsCodec: const StandardMessageCodec(),
              onFocus: () => p.onFocusChanged(true),
            )
            ..addOnPlatformViewCreatedListener(p.onPlatformViewCreated)
            ..addOnPlatformViewCreatedListener(_listen)
            ..create(),
    );
  }
}
