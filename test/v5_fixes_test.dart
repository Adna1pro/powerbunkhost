import 'package:flutter_test/flutter_test.dart';
import 'package:powerbunkhost/features/charge/charge_filters.dart';
import 'package:powerbunkhost/models/station.dart';

void main() {
  test('plus codes are stripped from shown addresses (M8)', () {
    expect(stripPlusCode('7M4Q+2X, Velachery, Chennai'), 'Velachery, Chennai');
    expect(stripPlusCode('Velachery, Chennai'), 'Velachery, Chennai');
    expect(stripPlusCode('GXWV+5R Chennai'), 'Chennai');
  });

  test('the list is sorted nearest first by default (M5)', () {
    const ChargeFilters f = ChargeFilters();
    expect(f.sort, ChargeSort.nearest);
    expect(f.count, 0);
    expect(f.summary, isNot(contains('Nearest')));
  });
}
