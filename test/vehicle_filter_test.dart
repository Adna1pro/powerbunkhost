import 'package:flutter_test/flutter_test.dart';
import 'package:powerbunkhost/features/charge/charge_filters.dart';
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/models/vehicle.dart';

Station _st(List<String> plugs) => Station(
  id: 'ocm_1',
  name: 'Test',
  address: '',
  lat: 13,
  lng: 80,
  connectors: plugs,
  ports: 1,
  kwPerPort: const [],
  kwMax: 30,
  operator: null,
  source: 'ocm',
  otherNames: const [],
);

void main() {
  test('active vehicle shows only stations with a plug that fits', () {
    final EvModel nexon = searchCatalog('nexon').single;
    final ChargeFilters f = const ChargeFilters().withPlugs(nexon.plugs);
    expect(f.active, isTrue);
    expect(f.matchesStation(_st(['CCS2'])), isTrue);
    expect(f.matchesStation(_st(['Type 2'])), isTrue);
    expect(f.matchesStation(_st(['3-pin'])), isFalse);
    expect(f.matchesStation(_st(const [])), isFalse);
  });

  test('Any vehicle (null plugs) filters nothing', () {
    const ChargeFilters f = ChargeFilters();
    expect(f.withPlugs(null).active, isFalse);
    expect(f.withPlugs(null).matchesStation(_st(['3-pin'])), isTrue);
  });

  test('catalog: brands per type and search', () {
    expect(brandsOf(VehicleType.car), contains('Tata'));
    expect(modelsOf(VehicleType.twoWheeler, 'Ather'), isNotEmpty);
    expect(searchCatalog('ather 450').length, greaterThanOrEqualTo(2));
    expect(searchCatalog('  '), isEmpty);
  });

  test('catalog: specs from the crawl', () {
    final EvModel nexon = findModel('Tata', 'Nexon EV')!;
    expect(nexon.plugs, ['CCS2', 'Type 2']);
    expect(nexon.batteries, isNotEmpty);
    expect(nexon.rangeKm, greaterThan(200));
    expect(nexon.specLine, contains('kWh'));
    expect(findModel('Ather', 'Rizta')!.plugs, contains('LECCS'));
    expect(findModel('MG', 'Comet EV')!.plugs, ['Type 2']);
    // Every model can be picked: no empty plug lists, no duplicates.
    final Set<String> names = {};
    for (final EvModel m in kEvCatalog) {
      expect(m.plugs, isNotEmpty, reason: m.name);
      expect(names.add('${m.type}|${m.name}'), isTrue, reason: m.name);
    }
  });
}
