import '../models/gun.dart';
import '../models/models.dart';
import 'registration_controller.dart';

bool _isSocket(Charger c) =>
    c.cat == ChargerCat.socket6a || c.cat == ChargerCat.socket16a;

/// Connectors this charger's guns may use.
List<String> wantedConnectors(Charger c) {
  if (c.cat == null || c.conn.contains('idk')) return const [];
  if (_isSocket(c)) return const ['socket'];
  return c.conn;
}

/// Keeps guns in step with the chosen connectors: every connector has at
/// least one gun, and none is left for a connector that was taken away.
Charger withSyncedGuns(Charger c) {
  final List<String> w = wantedConnectors(c);
  if (w.isEmpty) return c.guns.isEmpty ? c : c.copyWith(guns: const <Gun>[]);
  final List<Gun> keep = c.guns.where((g) => w.contains(g.connector)).toList();
  for (final String x in w) {
    if (keep.any((g) => g.connector == x)) continue;
    if (keep.length >= maxGuns) {
      // Make room: drop the last gun of a connector that has several.
      final int spare = keep.lastIndexWhere(
        (g) => keep.where((o) => o.connector == g.connector).length > 1,
      );
      if (spare < 0) break;
      keep.removeAt(spare);
    }
    keep.add(Gun(id: nextGunId(keep)!, connector: x));
  }
  keep.sort((a, b) => a.id.compareTo(b.id));
  return c.copyWith(guns: keep);
}

/// How many guns this charger has with [connector].
int gunsOf(Charger c, String connector) =>
    c.guns.where((g) => g.connector == connector).length;

/// The serial is optional for sockets and when the host picked "I don't
/// know my connector" (they may not have the label at hand). (H2)
bool serialRequired(Charger c) => !_isSocket(c) && !c.conn.contains('idk');

/// Used by the Continue button and by submit.
bool gunsAndSerialOk(Charger c) => gunsAndSerialMissing(c) == null;

/// What still blocks Continue on the guns/serial part, in words, or null
/// when nothing does. Shown under the grey button. (H2)
String? gunsAndSerialMissing(Charger c) {
  if (c.cat == null) return null;
  final bool gunsOk = c.conn.contains('idk') ||
      (c.guns.isNotEmpty && c.guns.length <= maxGuns);
  if (!gunsOk) {
    return c.guns.isEmpty
        ? 'Add at least one cable.'
        : 'A charger can have up to $maxGuns cables.';
  }
  if (serialRequired(c) && c.serial.trim().length < 3) {
    return 'Add the serial number, at least 3 characters.';
  }
  return null;
}

String gunConnectorLabel(Charger c, Gun g) {
  const names = {
    'type1': 'Type 1',
    'type2': 'Type 2',
    'ccs2': 'CCS2',
    'chademo': 'CHAdeMO',
    'gbt': 'GB/T',
    'socket': 'Socket',
  };
  if (g.connector == 'other') {
    final String o = c.otherConnector.trim();
    return o.isEmpty ? 'Your plug' : o;
  }
  return names[g.connector] ?? g.connector;
}

extension GunActions on RegistrationController {
  void addGunOf(int i, String connector) => editCharger(i, (c) {
    final String? id = nextGunId(c.guns);
    if (id == null || !wantedConnectors(c).contains(connector)) return c;
    return c.copyWith(
      guns: [
        ...c.guns,
        Gun(id: id, connector: connector),
      ],
    );
  });

  /// Every connector keeps at least one gun.
  void removeGunOf(int i, String connector) => editCharger(i, (c) {
    if (gunsOf(c, connector) < 2) return c;
    final Gun last = c.guns.lastWhere((g) => g.connector == connector);
    return c.copyWith(guns: c.guns.where((g) => g.id != last.id).toList());
  });

  void setSerial(int i, String v) =>
      editCharger(i, (c) => c.copyWith(serial: v));
}