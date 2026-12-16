import 'package:flutter_test/flutter_test.dart';
import 'package:powerbunkhost/models/charge_request.dart';
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/services/ocm_service.dart';

void main() {
  test('Open Charge Map titles map to app plug names', () {
    expect(OcmService.plugName('CCS (Type 2)'), 'CCS2');
    expect(OcmService.plugName('CCS (Type 1)'), 'CCS1');
    expect(OcmService.plugName('Type 2 (Socket Only)'), 'Type 2');
    expect(OcmService.plugName('CHAdeMO'), 'CHAdeMO');
    expect(OcmService.plugName('GB-T DC - GB/T 20234.3'), 'GB/T');
    expect(OcmService.plugName('Type D (IS 1293)'), '3-pin');
    expect(OcmService.plugName('Avcon'), isNull);
  });

  test('Open Charge Map JSON becomes stations', () {
    const String body = '''
[{"ID": 123, "NumberOfPoints": 2,
  "AddressInfo": {"Title": "Beach EV", "AddressLine1": "ECR", "Town": "Puducherry",
                  "Latitude": 11.93, "Longitude": 79.83},
  "OperatorInfo": {"Title": "Tata Power"},
  "Connections": [
    {"ConnectionType": {"Title": "CCS (Type 2)"}, "PowerKW": 60, "Quantity": 1},
    {"ConnectionType": {"Title": "Type 2 (Socket Only)"}, "PowerKW": 7.4}
  ]},
 {"ID": 9, "AddressInfo": {"Title": "No position"}}]''';
    final List<Station> s = OcmService.parse(body);
    expect(s, hasLength(1));
    expect(s.first.id, 'ocm_123');
    expect(s.first.connectors, ['CCS2', 'Type 2']);
    expect(s.first.kwMax, 60);
    expect(s.first.ports, 2);
    expect(s.first.operator, 'Tata Power');
    expect(s.first.address, 'ECR, Puducherry');
  });

  test(
    'requests: pending expires after 30 min, accepted goes stale after 6 h',
    () {
      ChargeRequest r(RequestStatus st, Duration age) => ChargeRequest(
        id: 'x',
        status: st,
        driverUid: 'd',
        driverName: '',
        driverPhone: '',
        hostUid: 'h',
        chargerId: 'c',
        chargerName: 'C',
        lat: 0,
        lng: 0,
        vehicle: '',
        plugs: const [],
        etaMin: 0,
        note: '',
        createdAt: DateTime.now().subtract(age),
      );
      expect(
        r(RequestStatus.pending, const Duration(minutes: 5)).isOpen,
        isTrue,
      );
      expect(
        r(RequestStatus.pending, const Duration(minutes: 31)).isOpen,
        isFalse,
      );
      expect(
        r(RequestStatus.accepted, const Duration(hours: 2)).isOpen,
        isTrue,
      );
      expect(
        r(RequestStatus.accepted, const Duration(hours: 7)).isOpen,
        isFalse,
      );
      expect(r(RequestStatus.done, Duration.zero).isOpen, isFalse);
    },
  );
}
