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

/// Keeps guns in step with the chosen connectors.
Charger withSyncedGuns(Charger c) {
  final List<String> w = wantedConnectors(c);
  if (w.isEmpty) return c.guns.isEmpty ? c : c.copyWith(guns: const <Gun>[]);
  final List<Gun> keep =
  c.guns.where((g) => w.contains(g.connector)).toList();
  if (keep.isEmpty) {
    for (final String x in w) {
      final String? id = nextGunId(keep);
      if (id == null) break;
      keep.add(Gun(id: id, connector: x));
    }
  }
  keep.sort((a, b) => a.id.compareTo(b.id));
  return c.copyWith(guns: keep);
}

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
        ? 'Add at least one gun to continue.'
        : 'Up to $maxGuns guns per charger.';
  }
  if (serialRequired(c) && c.serial.trim().length < 3) {
    return 'Enter the serial number from the charger label (3+ characters).';
  }
  return null;
}

String gunConnectorLabel(Charger c, Gun g) {
  const names = {
    'type1': 'Type 1',
    'type2': 'Type 2',
    'ccs2': 'CCS2',
    'chademo': 'CHAdeMO',
    'gbt': 'GB/T DC',
    'socket': 'Socket',
  };
  if (g.connector == 'other') {
    final String o = c.otherConnector.trim();
    return o.isEmpty ? 'Other' : 'Other: $o';
  }
  return names[g.connector] ?? g.connector;
}

extension GunActions on RegistrationController {
  void addGun(int i) => editCharger(i, (c) {
    final List<String> w = wantedConnectors(c);
    final String? id = nextGunId(c.guns);
    if (w.isEmpty || id == null) return c;
    final String conn = w.firstWhere(
            (x) => !c.guns.any((g) => g.connector == x),
        orElse: () => w.first);
    return c.copyWith(guns: [...c.guns, Gun(id: id, connector: conn)]);
  });

  /// Only a gun that shares its connector with another gun can be removed.
  void removeGun(int i, String id) => editCharger(i, (c) {
    final Gun g = c.guns.firstWhere((x) => x.id == id,
        orElse: () => const Gun(id: '', connector: ''));
    if (g.id.isEmpty ||
        c.guns.where((x) => x.connector == g.connector).length < 2) {
      return c;
    }
    return c.copyWith(guns: c.guns.where((x) => x.id != id).toList());
  });

  void setGunConnector(int i, String id, String connector) =>
      editCharger(i, (c) => wantedConnectors(c).contains(connector)
          ? c.copyWith(guns: [
        for (final g in c.guns)
          g.id == id ? g.copyWith(connector: connector) : g
      ])
          : c);

  void toggleGunService(int i, String id) => editCharger(
      i,
          (c) => c.copyWith(guns: [
        for (final g in c.guns)
          g.id == id ? g.copyWith(inService: !g.inService) : g
      ]));

  void setSerial(int i, String v) =>
      editCharger(i, (c) => c.copyWith(serial: v));
}