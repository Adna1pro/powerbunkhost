import 'package:flutter_test/flutter_test.dart';
import 'package:powerbunkhost/features/charge/charge_filters.dart';
import 'package:powerbunkhost/features/charge/charge_models.dart';
import 'package:powerbunkhost/features/charge/station_facets.dart';
import 'package:powerbunkhost/models/charge_request.dart';
import 'package:powerbunkhost/models/charge_session.dart';
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/models/vehicle.dart';
import 'package:powerbunkhost/screens/green_impact_screen.dart' show inr;
import 'package:powerbunkhost/services/ocm_service.dart';
import 'package:powerbunkhost/services/search_intent.dart';

Station st(
  String id, {
  String name = 'Charger',
  String address = '',
  List<String> plugs = const ['CCS2'],
  double? kw = 60,
  String? op,
  String source = 'ocm',
  int? free,
  int? of,
  double? rating,
  String? access,
}) => Station(
  id: id,
  name: name,
  address: address,
  lat: 13,
  lng: 80.2,
  connectors: plugs,
  ports: 2,
  kwPerPort: const [],
  kwMax: kw,
  operator: op,
  source: source,
  otherNames: const [],
  freeNow: free,
  freeOf: of,
  rating: rating,
  access: access,
);

void main() {
  test('facets come from the data we have', () {
    final Station mall = st(
      'a',
      name: 'Tata Power EZ Charge - Phoenix Marketcity',
      plugs: ['CCS2', 'Type 2'],
      kw: 150,
    );
    expect(placesOf(mall), contains('mall'));
    expect(networkOf(mall), 'Tata Power');
    expect(vehiclesOf(mall), containsAll(['car', 'bus']));
    expect(vehiclesOf(st('b', plugs: ['3-pin'], kw: 3.3)), {'bike', 'three'});
    expect(placesOf(st('c', name: 'Kathipara Junction')), isEmpty);
    expect(OcmService.accessOf('Public - Membership Required'), 'restricted');
    expect(OcmService.accessOf('Private - Restricted Access'), 'private');
    expect(OcmService.accessOf('Public'), 'public');
    expect(accessOf(st('d')), 'public'); // not stated
  });

  test('advanced filters match, and unknown never matches', () {
    final Station live = st('a', free: 2, of: 4, rating: 4.4);
    final Station busy = st('b', free: 0, of: 2, rating: 3.2);
    final Station quiet = st('c');
    const ChargeFilters free = ChargeFilters(freeNow: true);
    expect(free.matchesStation(live), isTrue);
    expect(free.matchesStation(busy), isFalse);
    expect(free.matchesStation(quiet), isFalse);
    const ChargeFilters four = ChargeFilters(minRating: 4);
    expect(four.matchesStation(live), isTrue);
    expect(four.matchesStation(busy), isFalse);
    expect(four.matchesStation(quiet), isFalse);
    const ChargeFilters priv = ChargeFilters(access: {'public'});
    expect(priv.matchesStation(st('d', access: 'private')), isFalse);
    expect(priv.matchesStation(quiet), isTrue);
  });

  test('copyWith can clear, equality covers every field', () {
    const ChargeFilters a = ChargeFilters(minKw: 60, places: {'mall'});
    expect(a.copyWith(minKw: null).minKw, isNull);
    expect(a.copyWith().minKw, 60);
    expect(a, const ChargeFilters(minKw: 60, places: {'mall'}));
    expect(a == a.copyWith(places: {'hotel'}), isFalse);
    expect(a.count, 2);
    expect(const ChargeFilters(sort: ChargeSort.cheapest).active, isFalse);
  });

  test('sort: fastest first, unknown last', () {
    final List<NearItem> items = [
      NearItem(1, hit: StationHit(st('slow', kw: 7), 1)),
      NearItem(2, hit: StationHit(st('none', kw: null), 2)),
      NearItem(3, hit: StationHit(st('fast', kw: 120), 3)),
    ];
    final List<String> ids = [
      for (final NearItem i in sortNear(items, ChargeSort.fastest))
        i.hit!.station.id,
    ];
    expect(ids, ['fast', 'slow', 'none']);
  });

  test('search understands filters as words', () {
    final SearchIntent a = parseSearch(
      'available fast chargers at malls near Adyar',
    );
    expect(a.freeNow, isTrue);
    expect(a.fast, isTrue);
    expect(a.places, {'mall'});
    expect(a.place, 'Adyar');
    expect(a.label, 'Available fast chargers at malls near Adyar');
    final SearchIntent b = parseSearch('cheapest bike chargers near me');
    expect(b.sort, 'cheapest');
    expect(b.vehicles, {'bike'});
    expect(b.nearMe, isTrue);
    // A named place keeps its words.
    expect(parseSearch('chargers near CMBT bus stand').place, 'Cmbt Bus Stand');
    expect(parseSearch('Phoenix mall').places, isEmpty);
  });

  test('green impact against petrol', () {
    final GreenImpact g = GreenImpact.of([
      ChargeSession(
        id: 's',
        kwh: 10,
        cost: 150,
        name: '',
        at: DateTime(2026, 12, 1),
      ),
    ], VehicleType.car);
    expect(g.km, 70);
    expect(g.litres, closeTo(4.667, 0.001));
    expect(g.petrolCost, closeTo(502.9, 0.1));
    expect(g.saved, closeTo(352.9, 0.1));
    expect(g.co2Saved, closeTo(10.78 - 7.2, 0.01));
    expect(inr(123456), '₹1,23,456');
    expect(inr(999), '₹999');

    final ChargeRequest done = ChargeRequest(
      id: 'r1',
      status: RequestStatus.done,
      driverUid: 'd',
      driverName: 'Ravi',
      driverPhone: '',
      hostUid: 'h',
      chargerId: 'c',
      chargerName: "A's AC",
      lat: 13,
      lng: 80,
      vehicle: '',
      plugs: const [],
      etaMin: 0,
      note: '',
      price: 14,
      amount: 252,
      createdAt: DateTime(2026, 12, 10),
    );
    expect(ChargeSession.fromRequest(done)!.kwh, 18);
  });
}
