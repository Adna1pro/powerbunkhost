import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;

/// Why the phone's location could not be used.
enum LocationIssue {
  none,

  /// The phone's Location switch is off.
  servicesOff,

  /// The user said "Don't allow" (can still be asked again).
  denied,

  /// "Don't ask again" / blocked: only the phone's app settings can fix it.
  deniedForever,

  /// Permission is fine but no position arrived in time.
  unavailable,
}

class LocationResult {
  const LocationResult.found(LatLng this.position) : issue = LocationIssue.none;
  const LocationResult.failed(this.issue) : position = null;

  final LatLng? position;
  final LocationIssue issue;
}

class LocationService {
  /// Checks the phone's location switch and permission (asking for the
  /// permission if needed) and returns the current position, or the reason
  /// why there is none. With [ask] false it never shows the permission
  /// question.
  Future<LocationResult> locate({bool ask = true}) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const LocationResult.failed(LocationIssue.servicesOff);
      }
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied && ask) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.deniedForever) {
        return const LocationResult.failed(LocationIssue.deniedForever);
      }
      if (perm == LocationPermission.denied) {
        return const LocationResult.failed(LocationIssue.denied);
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      return LocationResult.found(LatLng(pos.latitude, pos.longitude));
    } on TimeoutException {
      return const LocationResult.failed(LocationIssue.unavailable);
    } catch (_) {
      return const LocationResult.failed(LocationIssue.unavailable);
    }
  }

  /// Opens the phone's Location settings (to switch Location on).
  Future<void> openLocationSettings() async {
    try {
      await Geolocator.openLocationSettings();
    } catch (_) {}
  }

  /// Opens this app's page in the phone's settings (to allow permission).
  Future<void> openAppSettings() async {
    try {
      await Geolocator.openAppSettings();
    } catch (_) {}
  }
}
