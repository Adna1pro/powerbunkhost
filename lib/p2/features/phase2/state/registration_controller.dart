// lib/features/phase2/state/registration_controller.dart
import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powerbunkhost/services/api/api_client.dart' show ApiException;
import '../../../core/config/charger_config.dart';
import '../data/photo_store.dart';
import '../data/repositories.dart';
import '../models/models.dart';
import 'gun_actions.dart';


// ---------- pure helpers ----------
bool pending(Charger c) => c.cat == null && c.idStatus == IdStatus.pending;

bool connectorComplete(Charger c) => c.conn.isNotEmpty &&
    (!c.conn.contains('other') || c.otherConnector.trim().length >= 3);

/// At least 3 characters and 2 letters, in any language, so "a" or "12"
/// doesn't pass as a name.
bool nameOk(String v) =>
    v.trim().length >= 3 &&
    RegExp(r'\p{L}', unicode: true).allMatches(v).length >= 2;

bool gate(Charger c) {
  if (pending(c)) return !c.seen;
  final needsCat = (c.p1 == Phase1Charger.socket || c.p1 == Phase1Charger.dc) && c.cat == null;
  const needsConn = {
    Phase1Charger.portable,
    Phase1Charger.wallbox,
    Phase1Charger.acfast,
    Phase1Charger.dc,
  };
  return needsCat || (needsConn.contains(c.p1) && !connectorComplete(c));
}

/// The first thing still needed before the answers can be sent, in words the
/// host can act on. Null = nothing.
String? missingFor(Registration r, {bool photos = false}) {
  if (!nameOk(r.name)) return 'Give your place a name, at least 3 characters.';
  if (r.vehicles.isEmpty) return 'Pick what can park at your place.';
  if (r.chargers.isEmpty) return 'Add a charger first.';
  if (photos) {
    final sets = [r.parking, for (final c in r.chargers) c.photos];
    if (sets.any((p) => p.isEmpty || p.length > 3)) {
      return 'Add 1 to 3 photos of your charger and of the parking spot.';
    }
    if (sets.expand((p) => p).any((x) => x.state != PhotoState.ok)) {
      return "One of your photos isn't added yet. Tap Edit next to Photos.";
    }
  }
  for (final c in r.chargers) {
    if (c.cat == null) {
      return switch (c.p1) {
        Phase1Charger.socket =>
          'Pick your socket to send this. Tap Edit next to Plug.',
        Phase1Charger.unknown =>
          'We need to know your charger type to go on. Write to us from '
              'Support and we will help.',
        _ => 'Pick how powerful your charger is. Tap Edit next to Plug.',
      };
    }
    final socket =
        c.cat == ChargerCat.socket6a || c.cat == ChargerCat.socket16a;
    if (!socket && !connectorComplete(c)) {
      return 'Pick your plug. Tap Edit next to Plug.';
    }
    final String? guns = gunsAndSerialMissing(c);
    if (guns != null) return guns;
    final spec = ChargerConfig.of(c.cat!);
    if (c.price == null || c.price! < spec.min || c.price! > spec.max) {
      return 'Set your price. Tap Edit next to Price.';
    }
    if (!(c.override?.valid ?? true)) return 'Check your days and hours.';
  }
  if (!r.common.valid) return 'Choose when drivers can come.';
  return null;
}

bool ready(Registration r, {bool photos = false}) =>
    missingFor(r, photos: photos) == null;

/// Not sent yet, or sent back to the host.
bool canSubmit(Registration r) =>
    r.status == RegStatus.draft ||
    r.status == RegStatus.corrections ||
    r.status == RegStatus.p1Approved;

// ---------- providers ----------
final offlineProvider = StateProvider<bool>((_) => false);
final phase1Provider = StateProvider<Phase1Data>((_) => Phase1Data.fallback);
final regProvider = NotifierProvider<RegistrationController, Registration>(RegistrationController.new);
final bootProvider =
FutureProvider<void>((ref) => ref.read(regProvider.notifier).init());

class RegistrationController extends Notifier<Registration> {
  Timer? _timer;
  bool _closed = false;
  late Registration _latest;

  @override
  Registration build() {
    final repo = ref.read(registrationRepoProvider);
    // Leaving Phase 2 with a save still waiting: send it now.
    ref.onDispose(() {
      _closed = true;
      if (_timer?.isActive ?? false) {
        _timer!.cancel();
        repo.save(_latest).catchError((_) {});
      }
    });
    _latest = const Registration();
    return _latest;
  }

  // ---------- boot ----------
  Future<void> init() async {
    final p1Repo = ref.read(phase1RepoProvider);
    final p1 = await p1Repo.load();
    ref.read(phase1Provider.notifier).state = p1;
    final saved = await ref.read(registrationRepoProvider).load();
    if (saved != null) {
      _adopt(saved);
      return;
    }
    final approved = await p1Repo.isApproved();
    _adopt(_fromPhase1(p1, approved ? RegStatus.p1Approved : RegStatus.p1Review));
  }

  Registration _fromPhase1(Phase1Data p, RegStatus s) => Registration(
    status: s,
    chargers: [
      for (var i = 0; i < p.chargers.length; i++)
        Charger(
          id: 'c${i + 1}',
          p1: p.chargers[i],
          cat: ChargerConfig.autoCat(p.chargers[i]),
          idStatus: p.chargers[i] == Phase1Charger.unknown ? IdStatus.pending : IdStatus.ok,
          conn: i < p.knownConnectors.length ? List.of(p.knownConnectors[i]) : [],
        ),
    ],
  );

  // ---------- internals ----------
  void _adopt(Registration r) {
    state = r;
    _latest = r;
  }

  void _set(Registration r) {
    _adopt(r);
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 800), () {
      flush().catchError((_) {});
    });
  }

  Future<void> flush() {
    _timer?.cancel();
    return ref
        .read(registrationRepoProvider)
        .save(_latest)
        .timeout(const Duration(seconds: 15));
  }

  /// Submit for the team's final check. Null = saved on the server,
  /// otherwise what went wrong, in words for the host.
  Future<String?> submitNow() async {
    final String? missing = missingFor(
      state,
      photos: ref.read(photoStoreProvider) != null,
    );
    if (missing != null) return missing;
    if (!canSubmit(state)) return 'You already sent this.';
    final Registration before = state;
    _adopt(state.copyWith(status: RegStatus.finalReview, clearCorrection: true));
    try {
      await flush();
      return null;
    } catch (e) {
      _adopt(before);
      // 400 = the server says what is wrong with the answers.
      return e is ApiException && e.status == 400
          ? e.message
          : "Couldn't send it. Check your connection and try again.";
    }
  }

  /// Lets the guns code edit one charger.
  void editCharger(int i, Charger Function(Charger) f) => _chg(i, f);

  void _chg(int i, Charger Function(Charger) f) {
    if (i < 0 || i >= state.chargers.length) return;
    final l = List<Charger>.of(state.chargers);
    l[i] = withSyncedGuns(f(l[i]));
    _set(state.copyWith(chargers: l));
  }

  List<Photo> _photos(int ci) => ci < 0 ? state.parking : state.chargers[ci].photos;

  void _setPhotos(int ci, List<Photo> l, {bool save = true}) {
    final cs = List<Charger>.of(state.chargers);
    if (ci >= 0) cs[ci] = cs[ci].copyWith(photos: l);
    final Registration r = ci < 0
        ? state.copyWith(parking: l)
        : state.copyWith(chargers: cs);
    save ? _set(r) : _adopt(r);
  }

  // ---------- step 1 ----------
  void setName(String v) => _set(state.copyWith(name: v));

  void toggleVehicle(String v) {
    final s = Set<String>.of(state.vehicles);
    s.contains(v) ? s.remove(v) : s.add(v);
    _set(state.copyWith(vehicles: s));
  }

  void markDraft() {
    if (state.status == RegStatus.p1Review || state.status == RegStatus.p1Approved) {
      _set(state.copyWith(status: RegStatus.draft));
    }
  }

  // ---------- photos ----------
  /// Uploads the file at [path] as a photo of charger [ci], or of the
  /// parking spot (-1). Null = it is stored, or was removed meanwhile.
  /// Otherwise what went wrong, in words for the host.
  Future<String?> addPhoto(int ci, String path, [int? replaceIdx]) async {
    final PhotoStore? store = ref.read(photoStoreProvider);
    if (store == null) return null;
    final list = List<Photo>.of(_photos(ci));
    final bool replace =
        replaceIdx != null && replaceIdx >= 0 && replaceIdx < list.length;
    if (!replace && list.length >= 3) return null;
    final sending = Photo(
      path: path,
      old: replace ? list[replaceIdx].stored : null,
    );
    replace ? list[replaceIdx] = sending : list.add(sending);
    _setPhotos(ci, list, save: false);
    Photo done;
    String? problem;
    try {
      final StoredPhoto p = await store.upload(
        path,
        ci < 0 ? PhotoKind.parking : PhotoKind.charger,
      );
      done = Photo(path: path, state: PhotoState.ok, id: p.id);
    } catch (e) {
      problem = e is PhotoRefused
          ? e.message
          : "Couldn't add the photo. Check your connection and try again.";
      done = Photo(path: path, state: PhotoState.failed, old: sending.old);
    }
    if (_closed || ci >= state.chargers.length) return null;
    // The host may have removed or added others while this one was sending.
    final now = List<Photo>.of(_photos(ci));
    final int at = now.indexWhere((p) => identical(p, sending));
    if (at < 0) return null;
    now[at] = done;
    _setPhotos(ci, now, save: problem == null);
    return problem;
  }

  void removePhoto(int ci, int idx) {
    final l = List<Photo>.of(_photos(ci));
    if (idx < 0 || idx >= l.length) return;
    l.removeAt(idx);
    _setPhotos(ci, l);
  }

  Future<String?> retryPhoto(int ci, int idx) async {
    final l = _photos(ci);
    if (idx < 0 || idx >= l.length) return null;
    return addPhoto(ci, l[idx].path, idx);
  }

  // ---------- compatibility ----------
  void setCat(int i, ChargerCat cat) => _chg(i, (c) {
    final dcChanged = ChargerConfig.isDc(c.cat) != ChargerConfig.isDc(cat);
    return c.copyWith(
      cat: cat,
      clearPrice: true,
      idStatus: IdStatus.ok,
      conn: dcChanged ? <String>[] : null,
      otherConnector: dcChanged ? '' : null,
    );
  });

  void markUnknown(int i) => _chg(
      i,
          (c) => c.copyWith(
        clearCat: true,
        clearPrice: true,
        idStatus: IdStatus.pending,
        seen: false,
        conn: <String>[],
        otherConnector: '',
      ));

  void markSeen(int i) => _chg(i, (c) => c.copyWith(seen: true));

  void setOtherConnector(int i, String value) => _chg(i, (c) =>
  c.conn.contains('other') ? c.copyWith(otherConnector: value) : c);

  void toggleConnector(int i, String v) => _chg(i, (c) {
    if (v == 'idk') {
      return c.copyWith(conn: c.conn.contains('idk') ? <String>[] : ['idk'], otherConnector: '');
    }
    final isDc = ChargerConfig.isDc(c.cat) || (c.cat == null && c.p1 == Phase1Charger.dc);
    final cur = c.conn.where((e) => e != 'idk').toList();
    if (isDc) {
      cur.contains(v) ? cur.remove(v) : cur.add(v);
    } else {
      final wasSelected = cur.contains(v);
      cur.clear();
      if (!wasSelected) cur.add(v);
    }
    return c.copyWith(conn: cur, otherConnector: cur.contains('other') ? c.otherConnector : '');
  });

  // ---------- price / availability / amenities ----------
  void setPrice(int i, int v) => _chg(i, (c) => c.copyWith(price: v));

  void setAvailability(Availability a) => _set(state.copyWith(common: a));

  void setOverride(int i, Availability? a) =>
      _chg(i, (c) => a == null ? c.copyWith(clearOverride: true) : c.copyWith(override: a));

  void toggleAmenity(String v) {
    final s = Set<String>.of(state.amenities);
    s.contains(v) ? s.remove(v) : s.add(v);
    _set(state.copyWith(amenities: s));
  }

  // ---------- submit + admin (demo helpers, to be removed) ----------
  void submit() {
    if (!ready(state) || !{RegStatus.draft, RegStatus.corrections, RegStatus.p1Approved}.contains(state.status)) return;
    _set(state.copyWith(status: RegStatus.finalReview, clearCorrection: true));
  }

  void identifyPending() {
    final l = [
      for (final c in state.chargers)
        pending(c)
            ? c.copyWith(cat: ChargerCat.acWallbox, idStatus: IdStatus.identified, clearPrice: true)
            : c
    ];
    _set(state.copyWith(chargers: l));
  }

  void approveFinal() => _set(state.copyWith(
    status: RegStatus.verified,
    clearCorrection: true,
    chargers: [for (final c in state.chargers) c.copyWith(verification: 'verified')],
  ));

  void requestCorrection(String text) =>
      _set(state.copyWith(status: RegStatus.corrections, correction: text));

  void approvePhase1() => _set(state.copyWith(status: RegStatus.p1Approved));

  /// scenario: wallbox | socket | dc | unknown | commercial
  Future<void> reset(String scenario) async {
    final base = await ref.read(phase1RepoProvider).load();
    final p = switch (scenario) {
      'socket' => base.copyWith(chargers: [Phase1Charger.socket], knownConnectors: [[]]),
      'dc' => base.copyWith(chargers: [Phase1Charger.dc], knownConnectors: [[]]),
      'unknown' => base.copyWith(chargers: [Phase1Charger.unknown], knownConnectors: [[]]),
      'commercial' => base.copyWith(
        hostType: HostType.commercial,
        chargers: [Phase1Charger.wallbox, Phase1Charger.dc, Phase1Charger.unknown],
        knownConnectors: [[], [], []],
      ),
      _ => base,
    };
    ref.read(phase1Provider.notifier).state = p;
    _set(_fromPhase1(p, RegStatus.p1Review));
  }
}