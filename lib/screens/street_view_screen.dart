import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/widgets/map_controls.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:powerbunkhost/widgets/street_view_panorama.dart';

/// Full-screen Street View: drag to look around, back returns to the map.
class StreetViewScreen extends StatefulWidget {
  const StreetViewScreen({
    super.key,
    required this.title,
    required this.position,
    this.panorama,
  });

  final String title;
  final LatLng position;

  /// Tests pass a stand-in, because the native view needs a real phone.
  final Widget Function(ValueChanged<bool> onResult)? panorama;

  /// With no answer from Google after this long, we stop waiting.
  static const Duration patience = Duration(seconds: 15);

  @override
  State<StreetViewScreen> createState() => _StreetViewScreenState();
}

class _StreetViewScreenState extends State<StreetViewScreen> {
  /// null = still loading.
  bool? _found;
  int _attempt = 0;
  Timer? _timeout;

  bool get _canShow => widget.panorama != null || StreetViewPanorama.supported;

  @override
  void initState() {
    super.initState();
    if (_canShow) {
      _wait();
    } else {
      _found = false;
    }
  }

  @override
  void dispose() {
    _timeout?.cancel();
    super.dispose();
  }

  void _wait() {
    _timeout?.cancel();
    _timeout = Timer(StreetViewScreen.patience, () => _onResult(false));
  }

  void _onResult(bool found) {
    // Once a photo is up, walking down the street never takes it away.
    if (!mounted || _found != null) return;
    _timeout?.cancel();
    setState(() => _found = found);
  }

  void _retry() {
    setState(() {
      _found = null;
      _attempt++; // a new key builds a fresh native view
    });
    _wait();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PbColors.cream,
      body: Stack(
        children: [
          if (_canShow && _found != false)
            Positioned.fill(
              // Keeps Google's logo above the phone's bottom bar.
              bottom: MediaQuery.paddingOf(context).bottom,
              child: KeyedSubtree(
                key: ValueKey<int>(_attempt),
                child:
                    widget.panorama?.call(_onResult) ??
                    StreetViewPanorama(
                      position: widget.position,
                      onResult: _onResult,
                    ),
              ),
            ),
          if (_found == null)
            Positioned.fill(
              child: ColoredBox(
                color: PbColors.cream,
                child: Center(
                  child: CircularProgressIndicator(
                    strokeWidth: 2.6,
                    color: PbColors.brand,
                  ),
                ),
              ),
            ),
          if (_found == false) Positioned.fill(child: _missing()),
          Positioned(
            top: MediaQuery.paddingOf(context).top + 12,
            left: 16,
            right: 16,
            child: Row(
              children: [
                MapControlButton(
                  icon: LucideIcons.arrowLeft300,
                  label: 'Back',
                  onTap: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 46),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: PbColors.white,
                      borderRadius: BorderRadius.circular(PbRadii.chip),
                      boxShadow: PbColors.floatShadow,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            widget.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: PbText.family,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: PbColors.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Google gives the same answer for "no photos" and for some loading
  /// problems, so the text does not claim to know which one it was.
  Widget _missing() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(32, 120, 32, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: PbColors.backdrop,
                shape: BoxShape.circle,
              ),
              child: Icon(LucideIcons.imageOff300, size: 30, color: PbColors.ink),
            ),
            const SizedBox(height: 18),
            Text(
              'No street photos here',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: PbText.family,
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: PbColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Google may not have photographed this street yet, '
              "or the photo couldn't load.",
              textAlign: TextAlign.center,
              style: PbText.bodySmall,
            ),
            const SizedBox(height: 24),
            PbButton(
              label: 'Back to map',
              onPressed: () => Navigator.of(context).pop(),
            ),
            if (_canShow) ...[
              const SizedBox(height: 6),
              TextButton(
                onPressed: _retry,
                child: Text(
                  'Try again',
                  style: TextStyle(
                    fontFamily: PbText.family,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: PbColors.ink,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
