import 'package:flutter_test/flutter_test.dart';
import 'package:powerbunkhost/models/station.dart';

void main() {
  const List<String> fields = [
    'id',
    'lat',
    'lng',
    'name',
    'address',
    'connectors',
    'ports',
    'kwMax',
    'operator',
    'src',
    'unverified',
  ];
  final Map<String, int> ix = {
    for (int i = 0; i < fields.length; i++) fields[i]: i,
  };

  test('unverified = 1 marks a station as PB unverified', () {
    final Station? s = Station.fromRow([
      'pbin_009366',
      16.7775,
      78.1343,
      'Manikanta',
      '',
      [],
      0,
      null,
      'ChargeZone',
      'pbin',
      1,
    ], ix);
    expect(s, isNotNull);
    expect(s!.isUnverified, isTrue);
    expect(s.source, 'pbin');
  });

  test('old rows without the field stay verified', () {
    final Station? s = Station.fromRow(
      [
        'ocm_1',
        13.0,
        80.2,
        'A',
        '',
        ['CCS2'],
        1,
        60,
        null,
        'ocm',
      ],
      {for (int i = 0; i < 10; i++) fields[i]: i},
    );
    expect(s!.isUnverified, isFalse);
    expect(s.acDcLabel, 'DC');
  });

  test('Indian plug types get an AC/DC label', () {
    final Station? s = Station.fromRow([
      'pbin_1',
      13.0,
      80.2,
      'B',
      '',
      ['Bharat AC-001', 'LEV DC'],
      2,
      15,
      'X',
      'pbin',
      0,
    ], ix);
    expect(s!.acDcLabel, 'AC + DC');
  });
}
