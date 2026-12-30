// Which of our stations get a photo, and is it the right place? Asks Google
// for 40 real stations with the app's own code and prints the pairs. No
// picture is loaded, so it costs 40 "Text Search Pro" calls at most.
//
//   flutter test tools/stations/photo_check_test.dart \
//     --dart-define-from-file=env.json
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/services/station_photo_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('station photos', () async {
    HttpOverrides.global = null; // flutter test blocks the network otherwise
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    final http.Response res = await http.get(
      Uri.parse('https://powerbunk-7ba9e.web.app/stations.v1.json'),
    );
    final Map<String, dynamic> file =
        jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final List<String> fields = (file['fields'] as List).cast<String>();
    final Map<String, int> ix = {
      for (int i = 0; i < fields.length; i++) fields[i]: i,
    };
    final List<Station> all = [
      for (final Object? r in file.values.whereType<List>().firstWhere(
        (v) => v.isNotEmpty && v.first is List,
      ))
        ?Station.fromRow(r! as List, ix),
    ]..shuffle(Random(7));
    bool chennai(Station s) =>
        (s.lat - 13.05).abs() < 0.2 && (s.lng - 80.22).abs() < 0.15;
    final List<Station> sample = [
      ...all.where(chennai).take(20),
      ...all.where((s) => !chennai(s)).take(20),
    ];
    final StationPhotoService service = StationPhotoService();
    int withPhotos = 0;
    for (final Station s in sample) {
      final int n = (await service.photosOf(s)).length;
      debugPrint('   $n photos');
      if (n > 0) withPhotos++;
    }
    debugPrint('$withPhotos of ${sample.length} stations have a photo');
  }, timeout: const Timeout(Duration(minutes: 3)));
}
