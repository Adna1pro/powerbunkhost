// ignore_for_file: depend_on_referenced_packages
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart'
    show LatLng;
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:powerbunkhost/models/charge_request.dart';
import 'package:powerbunkhost/models/saved_charger.dart';
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/models/vehicle.dart';
import 'package:powerbunkhost/services/engagement_repository.dart';
import 'package:powerbunkhost/services/google_ev_service.dart';
import 'package:powerbunkhost/services/ocm_service.dart';
import 'package:powerbunkhost/services/public_charger_repository.dart';
import 'package:powerbunkhost/services/report_repository.dart';
import 'package:powerbunkhost/services/request_repository.dart';
import 'package:powerbunkhost/services/saved_repository.dart';
import 'package:powerbunkhost/services/station_index.dart';
import 'package:powerbunkhost/services/user_repository.dart';
import 'package:powerbunkhost/services/vehicle_repository.dart';

/// Services for tests of the real map screen: empty, offline, no Firebase.

class FakeNothing {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class FakeEngagement extends FakeNothing implements EngagementRepository {
  final List<String> logged = [];
  @override
  Future<void> log(Station s, String kind) async => logged.add(kind);
  @override
  Future<Map<String, int>> totals(List<String> ids) async => {};
}

class FakeSaved extends FakeNothing implements SavedRepository {
  @override
  Stream<List<SavedCharger>> watch() => const Stream.empty();
}

class FakeReports extends FakeNothing implements ReportRepository {}

class FakeUsers extends FakeNothing implements UserRepository {}

class FakeOcm extends FakeNothing implements OcmService {
  @override
  bool get enabled => false;
}

class FakeGoogle extends FakeNothing implements GoogleEvService {
  @override
  Future<List<Station>?> near(LatLng p, {double radiusM = 5000}) async => null;
}

class FakeRequests extends FakeNothing implements RequestRepository {
  @override
  Stream<List<ChargeRequest>> watchMine() => const Stream.empty();
}

class FakeVehicles extends FakeNothing implements VehicleRepository {
  @override
  Stream<List<Vehicle>> watch() => const Stream.empty();
}

class FakePublic extends FakeNothing implements PublicChargerRepository {
  FakePublic(this.list);
  final List<Station> list;
  @override
  Stream<List<Station>> watch() => Stream.value(list);
  @override
  void near(double lat, double lng) {}
}

class FakeIndex extends StationIndex {
  @override
  Future<void> init() async {}
  @override
  Future<void> refresh() async {}
  @override
  bool get hasFile => isReady;
}

class FakeGps extends GeolocatorPlatform with MockPlatformInterfaceMixin {
  FakeGps(this.allowed);
  final bool allowed;
  @override
  Future<bool> isLocationServiceEnabled() async => true;
  @override
  Future<LocationPermission> checkPermission() async => allowed
      ? LocationPermission.whileInUse
      : LocationPermission.deniedForever;
  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async => Position(
    latitude: 13,
    longitude: 80.2,
    timestamp: DateTime(2026),
    accuracy: 5,
    altitude: 0,
    altitudeAccuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 0,
    speedAccuracy: 0,
  );
  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) =>
      const Stream.empty();
}
