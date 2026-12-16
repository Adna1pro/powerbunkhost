import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:powerbunkhost/models/vehicle.dart';
import 'package:powerbunkhost/services/ev_catalog_sync.dart';

void main() {
  tearDown(EvCatalog.reset);

  test('every built-in model survives the trip to Firestore and back', () {
    for (final EvModel m in kEvCatalog) {
      final EvModel? back = EvModel.tryFromMap(m.toMap());
      expect(back, isNotNull, reason: m.name);
      expect(back!.toMap(), m.toMap(), reason: m.name);
    }
  });

  test('every built-in model has its own Firestore document id', () {
    final Map<String, String> seen = {};
    for (final EvModel m in kEvCatalog) {
      final String? other = seen[m.id];
      expect(other, isNull, reason: '${m.name} and $other share ${m.id}');
      seen[m.id] = m.name;
    }
  });

  test('online documents: hidden dropped, broken skipped, sorted by order', () {
    final List<EvModel> list = EvCatalogSync.fromDocs([
      {'type': 'car', 'brand': 'Zed', 'model': 'New One', 'plugs': ['CCS2']},
      {'type': 'car', 'brand': 'Tata', 'model': 'Nexon EV', 'order': 20},
      {'type': 'car', 'brand': 'Tata', 'model': 'Curvv EV', 'order': 10},
      {'type': 'car', 'brand': 'Old', 'model': 'Gone', 'hidden': true},
      {'type': 'car', 'brand': '', 'model': 'No brand'},
    ]);
    expect([for (final EvModel m in list) m.name], [
      'Tata Curvv EV',
      'Tata Nexon EV',
      'Zed New One',
    ]);
  });

  test('pickers and search use the list that is loaded', () {
    EvCatalog.replace(const [
      EvModel(VehicleType.car, 'Testla', 'Model Q', [kCcs2]),
    ]);
    expect(brandsOf(VehicleType.car), ['Testla']);
    expect(searchCatalog('model q').single.brand, 'Testla');
    expect(findModel('Tata', 'Nexon EV'), isNull);

    EvCatalog.replace(const []); // ignored: never blank the pickers
    expect(brandsOf(VehicleType.car), ['Testla']);
  });

  // Writes tools/ev_catalog/ev_models.json for the seed script. Runs only
  // when asked:
  //   EXPORT_EV_CATALOG=1 flutter test test/ev_catalog_test.dart
  test(
    'export built-in catalog for seeding',
    () {
      final List<Map<String, dynamic>> rows = [
        for (int i = 0; i < kEvCatalog.length; i++)
          {
            'id': kEvCatalog[i].id,
            ...kEvCatalog[i].toMap(),
            // Gaps of 10 leave room to slot a new model between two.
            'order': (i + 1) * 10,
          },
      ];
      File('tools/ev_catalog/ev_models.json').writeAsStringSync(
        '${const JsonEncoder.withIndent('  ').convert(rows)}\n',
      );
    },
    skip: Platform.environment['EXPORT_EV_CATALOG'] == null
        ? 'set EXPORT_EV_CATALOG=1 to write the seed file'
        : false,
  );
}
