import 'package:flutter_test/flutter_test.dart';
import 'package:powerbunkhost/models/open_hours.dart';
import 'package:powerbunkhost/services/google_ev_service.dart';
import 'package:powerbunkhost/services/search_intent.dart';

void main() {
  test('"show chargers near Adyar" asks Google only about Adyar', () {
    final SearchIntent i = parseSearch('show chargers near Adyar');
    expect(i.place, 'Adyar');
    expect(i.aboutChargers, isTrue);
    expect(i.route, isFalse);
    expect(i.label, 'Chargers near Adyar');
  });

  test('filters, operator and place are pulled apart', () {
    final SearchIntent i = parseSearch('fast CCS2 tata power chargers in Anna Nagar');
    expect(i.fast, isTrue);
    expect(i.plugs, ['CCS2']);
    expect(i.operator, 'Tata Power');
    expect(i.place, 'Anna Nagar');
  });

  test('near me and kW', () {
    final SearchIntent i = parseSearch('50 kw chargers near me');
    expect(i.minKw, 50);
    expect(i.place, '');
    expect(i.nearMe, isTrue);
  });

  test('routes', () {
    final SearchIntent a = parseSearch('to Guindy');
    expect(a.route, isTrue);
    expect(a.place, 'Guindy');
    final SearchIntent b = parseSearch('Guindy to OMR');
    expect(b.route, isTrue);
    expect(b.routeFrom, 'Guindy');
    expect(b.place, 'Omr');
    final SearchIntent c = parseSearch('chargers on the way to Pondicherry');
    expect(c.route, isTrue);
    expect(c.place, 'Pondicherry');
  });

  test('a plain place is a place', () {
    final SearchIntent i = parseSearch('Phoenix mall');
    expect(i.place, 'Phoenix Mall');
    expect(i.route, isFalse);
    expect(i.nearMe, isFalse);
  });

  test('host hours: open now / closed', () {
    final OpenHours h = OpenHours.fromMap({
      'mode': 'set',
      'days': [0, 1, 2, 3, 4],
      'allDay': false,
      'from': 9 * 60,
      'to': 21 * 60,
    })!;
    expect(h.isOpenAt(DateTime(2026, 12, 11, 10)), isTrue); // Friday 10 AM
    expect(h.isOpenAt(DateTime(2026, 12, 11, 22)), isFalse);
    expect(h.isOpenAt(DateTime(2026, 12, 12, 10)), isFalse); // Saturday
    expect(h.label(DateTime(2026, 12, 11, 10)), 'Open until 9 PM');
  });

  test('Google EV stations with live availability', () {
    const String body = '''
{"places": [{"id": "abc", "displayName": {"text": "Zeon Guindy"},
  "location": {"latitude": 13.01, "longitude": 80.21},
  "evChargeOptions": {"connectorCount": 4, "connectorAggregation": [
    {"type": "EV_CONNECTOR_TYPE_CCS_COMBO_2", "maxChargeRateKw": 60, "count": 2, "availableCount": 1},
    {"type": "EV_CONNECTOR_TYPE_TYPE_2", "maxChargeRateKw": 7.4, "count": 2, "availableCount": 2}
  ]}}]}''';
    final s = GoogleEvService.parse(body).single;
    expect(s.id, 'g_abc');
    expect(s.connectors, ['CCS2', 'Type 2']);
    expect(s.kwMax, 60);
    expect(s.liveStatus, '3 of 4 free');
  });
}
