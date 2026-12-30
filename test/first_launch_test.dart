import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:powerbunkhost/services/side_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const SideStore store = SideStore();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a new person starts on the map', () async {
    expect(await store.load(null), HomeTab.charge);
    expect(await store.load('new'), HomeTab.charge);
  });

  test('Host is remembered for the account that chose it, nobody else', () async {
    await store.save('asha', HomeTab.host);
    expect(await store.load('asha'), HomeTab.host);
    expect(await store.load('ravi'), HomeTab.charge);
    await store.save('asha', HomeTab.charge);
    expect(await store.load('asha'), HomeTab.charge);
  });

  test('the old choice, kept for the whole phone, no longer counts', () async {
    SharedPreferences.setMockInitialValues({'default_tab': 'host'});
    expect(await store.load('asha'), HomeTab.charge);
  });

  test('settings stay out of the Android backup', () {
    const String res = 'android/app/src/main';
    final String manifest = File('$res/AndroidManifest.xml').readAsStringSync();
    expect(manifest, contains('@xml/backup_rules'));
    expect(manifest, contains('@xml/data_extraction_rules'));
    for (final (String f, int n) in [
      ('backup_rules', 1),
      ('data_extraction_rules', 2),
    ]) {
      expect(
        'FlutterSharedPreferences.xml'
            .allMatches(File('$res/res/xml/$f.xml').readAsStringSync())
            .length,
        n,
      );
    }
  });
}
