import 'dart:async';
import 'package:powerbunkhost/services/side_store.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:powerbunkhost/models/charger.dart';
import 'package:powerbunkhost/models/charger_change.dart';
import 'package:powerbunkhost/services/charger_repository.dart';
import 'package:powerbunkhost/services/user_repository.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:powerbunkhost/services/host_registration_service.dart';
import 'package:powerbunkhost/services/location_service.dart';
import 'package:powerbunkhost/services/otp_service.dart';
import 'package:powerbunkhost/services/places_service.dart';

export 'package:powerbunkhost/services/side_store.dart' show HomeTab;

enum OnboardingStep {
  phone,
  otp,
  property,
  facility,
  location,
  success,
  dashboard,
}

enum UserRole { user, host }

enum PropertyType { individual, commercial }

enum FacilityType { socket, ev }

enum ChargerType { wallbox, portable, dcFast, unsure }

enum LocationTag { detected, adjusted, searched, manual, saved }

enum VerifyResult { success, wrong, tooMany, failed }

class OnboardingState extends ChangeNotifier {
  /// Creates users/{uid} on first login. A failure here must not block
  /// the user (their login already worked), so we log it and move on.
  /// Startup (Step 5) calls ensureUser again as a safety net.
  Future<void> _ensureUserDoc() async {
    final fb = FirebaseAuth.instance.currentUser;
    final users = _users;
    if (fb == null || users == null) return;
    try {
      await users.ensureUser(fb, phone: phoneE164);
    } catch (e) {
      debugPrint('ensureUser failed: $e');
    }
  }

  OnboardingState(
      this._otp, {
        HostRegistrationService? registration,
        LocationService? location,
        PlacesService? places,
        this._users,
        this._chargers,
        OnboardingStep initialStep = OnboardingStep.phone,
      })  : _registration = registration ?? MockHostRegistrationService(),
        _loc = location ?? LocationService(),
        _places = places ?? PlacesService() {
    _step = initialStep;
    _loadSide(FirebaseAuth.instance.currentUser?.uid, open: true);

    // Logged out while using the app (deleted account, Log out button...):
    // go back to the phone screen.
    _authSub = FirebaseAuth.instance.authStateChanges().listen((user) {
      _loadSide(user?.uid, open: false);
      if (user == null && _step.index >= OnboardingStep.property.index) {
        restart();
      }
    });
  }

  final OtpService _otp;
  final HostRegistrationService _registration;
  final LocationService _loc;
  final ChargerRepository? _chargers;
  final UserRepository? _users;
  StreamSubscription<User?>? _authSub;
  final PlacesService _places;
  OtpService get otpService => _otp;

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _resendTimer?.cancel();
    _authSub?.cancel();
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  // ------------------------------------------------------------------
  // Navigation
  // ------------------------------------------------------------------
  OnboardingStep _step = OnboardingStep.phone;
  bool _forward = true;

  OnboardingStep get step => _step;

  /// Direction of the last move, used by the slide transition.
  bool get isForward => _forward;

  /// Steps that show a back button in the HTML.
  bool get canGoBack =>
      _step == OnboardingStep.otp ||
          _step == OnboardingStep.property ||
          _step == OnboardingStep.facility ||
          _step == OnboardingStep.location;

  bool _addingAnother = false;

  /// The charger being edited (property > facility > location re-run with
  /// its current values). null = adding a new one.
  Charger? _editing;
  bool get isEditing => _editing != null;

  /// The host picked another kind of place, or another charger, than this
  /// charger has now: the rest of the questions start empty.
  bool get propertyChanged =>
      _editing != null &&
      _property != null &&
      _property!.name != _editing!.property;
  bool get kindChanged =>
      _editing != null &&
      _facility != null &&
      (_facility == FacilityType.socket || _charger != null) &&
      _kindFromSelection() != _editing!.kind;

  HomeTab _tab = HomeTab.charge;
  HomeTab get tab => _tab;

  /// Which tab the app opens on: the map, unless this person chose Host in
  /// Profile.
  HomeTab _defaultTab = HomeTab.charge;
  HomeTab get defaultTab => _defaultTab;
  final SideStore _sides = const SideStore();
  String? _sideUid; // whose choice _defaultTab is

  /// Reads which side [uid] opens the app on. Only the app's start moves to
  /// it ([open]); signing in later leaves the person where they are.
  Future<void> _loadSide(String? uid, {required bool open}) async {
    if (uid == _sideUid && !open) return;
    _sideUid = uid;
    _defaultTab = HomeTab.charge;
    final HomeTab t = await _sides.load(uid);
    if (_disposed || uid != _sideUid) return;
    _defaultTab = t;
    if (open) _tab = t;
    notifyListeners();
  }

  Future<void> setDefaultTab(HomeTab t) async {
    if (t == _defaultTab) return;
    _defaultTab = t;
    notifyListeners();
    await _sides.save(FirebaseAuth.instance.currentUser?.uid, t);
  }

  /// The Driver / Host switch in Profile: shows that side now, and opens the
  /// app on it next time.
  void switchTo(HomeTab t) {
    setTab(t);
    setDefaultTab(t);
  }

  void setTab(HomeTab t) {
    if (t == _tab) return;
    _tab = t;
    notifyListeners();
  }

  void goTo(OnboardingStep target, {bool? forward}) {
    if (target == _step) return;
    _forward = forward ?? target.index > _step.index;
    _step = target;
    if (target == OnboardingStep.dashboard) {
      _addingAnother = false;
      _editing = null;
    }
    notifyListeners();
  }

  void next() {
    if (_step.index < OnboardingStep.values.length - 1) {
      goTo(OnboardingStep.values[_step.index + 1]);
    }
  }

  void back() {
    if (!canGoBack) return;
    if (_step == OnboardingStep.property &&
        (_addingAnother || _editing != null)) {
      goTo(OnboardingStep.dashboard, forward: false);
      return;
    }
    goTo(OnboardingStep.values[_step.index - 1]);
  }

  /// "Add another charger": a fresh run of property, facility and location.
  void startAddCharger() {
    _editing = null;
    _property = null;
    _facility = null;
    _charger = null;
    _resetLocation();
    _addingAnother = true;
    goTo(OnboardingStep.property, forward: true);
  }

  /// "Change" on a charger: the same three screens, already filled in with
  /// that charger's property, type and location (or with the change the host
  /// started earlier), then Phase 2.
  void startEditCharger(Charger original) {
    _editing = original;
    final ChargerBasics? pending = original.pendingChange;
    final Charger c = pending == null
        ? original
        : original.withBasics(pending);
    _addingAnother = false;

    _property = c.property == 'commercial'
        ? PropertyType.commercial
        : PropertyType.individual;
    switch (c.kind) {
      case ChargerKind.homeSocket:
        _facility = FacilityType.socket;
        _charger = null;
      case ChargerKind.acCharger:
        _facility = FacilityType.ev;
        _charger = ChargerType.wallbox;
      case ChargerKind.portable:
        _facility = FacilityType.ev;
        _charger = ChargerType.portable;
      case ChargerKind.dcFast:
        _facility = FacilityType.ev;
        _charger = ChargerType.dcFast;
      case ChargerKind.evCharger:
        _facility = FacilityType.ev;
        _charger = ChargerType.unsure;
    }

    // Location: start from the saved pin, no GPS detection.
    _geoToken++;
    _searchSeq++;
    _center = LatLng(c.lat, c.lng);
    _moveSeq++;
    _detecting = false;
    _resolving = false;
    _locationDenied = true; // no blue "you are here" dot until recentered
    _tag = LocationTag.saved;
    _locationSelected = true; // "Confirm location" is ready straight away
    _locTitle = c.addressTitle;
    _locSubtitle = c.addressSubtitle;
    if (_locTitle.isEmpty && _locSubtitle.isEmpty) {
      _locTitle = 'Saved location';
    }
    _suggestions = const [];
    _searchError = null;
    _session = null;

    goTo(OnboardingStep.property, forward: true);
  }

  /// DEVELOPER / TESTING HELPER ONLY: reset everything and go to Screen 1.
  /// Also runs automatically when the user logs out or deletes the account.
  void restart() {
    _tab = HomeTab.charge; // the next person starts on the map
    _resendTimer?.cancel();
    _countryCode = '+91';
    _phone = '';
    _sending = false;
    _sendError = null;
    _verifying = false;
    _verified = false;
    _otpError = null;
    _resendSeconds = 0;
    _role = UserRole.host;
    _property = null;
    _facility = null;
    _charger = null;
    _notifyMe = false;
    _submitting = false;
    _resetLocation();
    _addingAnother = false;
    _editing = null;
    _forward = false;
    _step = OnboardingStep.phone;
    notifyListeners();
  }

  // ------------------------------------------------------------------
  // Phone (Screen 1)
  // ------------------------------------------------------------------
  static const List<String> countryCodes = ['+91', '+971', '+65', '+44'];

  String _countryCode = '+91';
  String _phone = ''; // digits only, max 10

  String get countryCode => _countryCode;
  String get phone => _phone;

  /// "98765 43210"
  String get formattedPhone => formatPhone(_phone);

  /// "+919876543210"
  String get phoneE164 => '$_countryCode$_phone';

  /// Must be 10 digits and start with 6-9.
  bool get isPhoneValid => RegExp(r'^[6-9]\d{9}$').hasMatch(_phone);

  static String formatPhone(String digits) => digits.length > 5
      ? '${digits.substring(0, 5)} ${digits.substring(5)}'
      : digits;

  void setCountryCode(String code) {
    _countryCode = code;
    notifyListeners();
  }

  void setPhone(String raw) {
    String d = raw.replaceAll(RegExp(r'\D'), '');
    if (d.length > 10) d = d.substring(0, 10);
    if (d == _phone) return;
    _phone = d;
    _verified = false;
    notifyListeners();
  }

  // ------------------------------------------------------------------
  // Send OTP + resend countdown
  // ------------------------------------------------------------------
  bool _sending = false;
  String? _sendError;
  int _resendSeconds = 0;
  Timer? _resendTimer;

  bool get sending => _sending;
  String? get sendError => _sendError;
  int get resendSeconds => _resendSeconds;

  void clearSendError() {
    if (_sendError == null) return;
    _sendError = null;
    notifyListeners();
  }

  // ------------------------------------------------------------------
  // Listing the charger (saved to Firestore)
  // ------------------------------------------------------------------
  bool _saving = false;
  bool get saving => _saving;

  /// What the user picked on screens 4-5, as the kind we store.
  ChargerKind _kindFromSelection() {
    if (_facility == FacilityType.socket) return ChargerKind.homeSocket;
    switch (_charger) {
      case ChargerType.wallbox:
        return ChargerKind.acCharger;
      case ChargerType.portable:
        return ChargerKind.portable;
      case ChargerType.dcFast:
        return ChargerKind.dcFast;
      default:
        return ChargerKind.evCharger;
    }
  }

  Charger? _changedCharger;

  /// The charger whose first half was just changed, handed out once so the
  /// host home can go straight on with Phase 2.
  Charger? takeChangedCharger() {
    final c = _changedCharger;
    _changedCharger = null;
    return c;
  }

  /// Saves the charger: a new one, or the changes to the one being edited.
  /// true = saved, false = failed (user can retry).
  Future<bool> listCharger() async {
    if (_saving) return false;
    final fb = FirebaseAuth.instance.currentUser;
    final chargers = _chargers;
    if (fb == null || chargers == null) return false;

    _saving = true;
    notifyListeners();
    try {
      // Safety net: make sure users/{uid} exists.
      await _users?.ensureUser(fb, phone: phoneE164);

      String locality = await _places.localityOf(_center);
      if (locality.isEmpty) {
        // Fallback: the city from the address, else the first address part.
        final src = _locSubtitle.isNotEmpty ? _locSubtitle : _locTitle;
        locality = src.split(',').first.trim();
      }

      final editing = _editing;
      if (editing != null) {
        _changedCharger = await chargers.startChange(
          fb.uid,
          editing.id,
          ChargerBasics(
            kind: _kindFromSelection(),
            property: _property?.name ?? 'individual',
            lat: _center.latitude,
            lng: _center.longitude,
            addressTitle: _locTitle,
            addressSubtitle: _locSubtitle,
            locality: locality,
          ),
        );
      } else {
        await chargers.addCharger(
          fb.uid,
          kind: _kindFromSelection(),
          property: _property?.name ?? 'individual',
          lat: _center.latitude,
          lng: _center.longitude,
          addressTitle: _locTitle,
          addressSubtitle: _locSubtitle,
          locality: locality,
        );
      }
      _saving = false;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('listCharger failed: $e');
      _saving = false;
      notifyListeners();
      return false;
    }
  }

  /// Returns true when the code was sent (and the 30s countdown started).
  Future<bool> sendOtp() async {
    if (_sending) return false;
    _sending = true;
    _sendError = null;
    notifyListeners();
    try {
      await _otp.sendOtp(phoneE164);
      _sending = false;
      _otpError = null;
      _startCountdown(30);
      notifyListeners();
      return true;
    } on OtpException catch (e) {
      _sending = false;
      _sendError = e.message;
      notifyListeners();
      return false;
    } catch (_) {
      _sending = false;
      _sendError = "Couldn't send the code. Please try again.";
      notifyListeners();
      return false;
    }
  }

  void _startCountdown(int seconds) {
    _resendTimer?.cancel();
    _resendSeconds = seconds;
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_resendSeconds > 0) {
        _resendSeconds--;
        notifyListeners();
      }
      if (_resendSeconds <= 0) t.cancel();
    });
  }

  // ------------------------------------------------------------------
  // Verify OTP (Screen 2)
  // ------------------------------------------------------------------
  static const String wrongCodeMessage =
      "That code doesn't match. Check your SMS and try again.";

  bool _verifying = false;
  bool _verified = false;
  String? _otpError;

  bool get verifying => _verifying;
  bool get verified => _verified;
  String? get otpError => _otpError;

  void clearOtpError() {
    if (_otpError == null) return;
    _otpError = null;
    notifyListeners();
  }

  Future<VerifyResult> verifyOtp(String code) async {
    if (_verifying) return VerifyResult.failed;
    _verifying = true;
    _otpError = null;
    notifyListeners();
    try {
      final bool ok = await _otp.verifyOtp(phoneE164, code);
      _verifying = false;
      if (ok) {
        await _ensureUserDoc();
        _verified = true;
        notifyListeners();
        return VerifyResult.success;
      }
      _otpError = wrongCodeMessage;
      notifyListeners();
      return VerifyResult.wrong;
    } on OtpRateLimitException catch (e) {
      _verifying = false;
      _otpError = e.message;
      notifyListeners();
      return VerifyResult.tooMany;
    } on OtpException catch (e) {
      _verifying = false;
      _otpError = e.message;
      notifyListeners();
      return VerifyResult.failed;
    } catch (_) {
      _verifying = false;
      _otpError = "Couldn't verify the code. Please try again.";
      notifyListeners();
      return VerifyResult.failed;
    }
  }

  // ------------------------------------------------------------------
  // Role, property, facility, charger (Screens 3 to 5)
  // ------------------------------------------------------------------
  UserRole _role = UserRole.host;
  PropertyType? _property;
  FacilityType? _facility;
  ChargerType? _charger;

  UserRole get role => _role;
  PropertyType? get property => _property;
  FacilityType? get facility => _facility;
  ChargerType? get charger => _charger;

  void setRole(UserRole r) {
    if (_role == r) return;
    _role = r;
    notifyListeners();
  }

  void selectProperty(PropertyType p) {
    _property = p;
    // DC Fast Charger is only offered to commercial hosts.
    if (p != PropertyType.commercial && _charger == ChargerType.dcFast) {
      _charger = null;
    }
    notifyListeners();
  }

  void selectFacility(FacilityType f) {
    _facility = f;
    if (f == FacilityType.socket) _charger = null;
    notifyListeners();
  }

  void selectCharger(ChargerType c) {
    _charger = c;
    notifyListeners();
  }

  // ------------------------------------------------------------------
  // Location (Screen 6): Google Maps, GPS, Places, Geocoding
  // ------------------------------------------------------------------
  static const LatLng _fallback = LatLng(13.0002, 80.2668); // Besant Nagar

  LatLng _center = _fallback;
  int _moveSeq = 0; // bump to make the map animate to _center
  bool _detecting = true;
  bool _resolving = false;
  bool _locationDenied = false;
  LocationTag _tag = LocationTag.detected;
  bool _locationSelected = false;
  String _locTitle = '';
  String _locSubtitle = '';
  int _geoToken = 0;

  List<PlaceSuggestion> _suggestions = const [];
  String? _searchError;
  String? _session;
  int _searchSeq = 0;

  LatLng get center => _center; // confirmed lat/lng for your backend
  int get moveSeq => _moveSeq;
  bool get locationSelected => _locationSelected;
  bool get cardLoading => _detecting || _resolving;
  List<PlaceSuggestion> get suggestions => _suggestions;
  String? get searchError => _searchError;
  String get locationTitle => _locTitle;
  /// The address line, without the building name when it repeats the
  /// title ("Olympia Tech Park" / "Olympia Tech Park, Guindy"). (H8)
  String get locationSubtitle {
    final String t = _locTitle.trim();
    final String s = _locSubtitle.trim();
    if (t.isNotEmpty && s.toLowerCase().startsWith(t.toLowerCase())) {
      return s.substring(t.length).replaceFirst(RegExp(r'^[,\s]+'), '');
    }
    return s;
  }

  String get tagLabel => switch (_tag) {
    LocationTag.detected => 'Detected location',
    LocationTag.adjusted => 'Pin adjusted',
    LocationTag.searched => 'Searched address',
    LocationTag.manual => 'Set manually',
    LocationTag.saved => 'Saved location',
  };

  String get mapStatus {
    if (_detecting) return 'Detecting your location…';
    if (needsSearch) {
      return _issue == LocationIssue.unavailable
          ? "Couldn't find you. Search your address."
          : 'Location is off. Search your address.';
    }
    if (_tag == LocationTag.detected) return 'Current location found';
    return 'Move the map to adjust the pin';
  }

  bool get mapStatusDone => !_detecting;

  /// true once the OS gave us a location (drives the blue "you are here" dot).
  bool get locationGranted => !_detecting && !_locationDenied;

  /// true when location is off and the user hasn't searched an address yet.
  /// The screen should show "Search your address" and keep Confirm disabled.
  bool get needsSearch => _locationDenied && _tag == LocationTag.manual;

  /// Why the phone's location could not be used (none = it worked).
  LocationIssue _issue = LocationIssue.none;
  LocationIssue get locationIssue => _issue;

  /// For the "Turn on location" / "Open settings" buttons.
  Future<void> openLocationSettings() => _loc.openLocationSettings();
  Future<void> openAppSettings() => _loc.openAppSettings();

  void _resetLocation() {
    _geoToken++;
    _searchSeq++;
    _center = _fallback;
    _moveSeq++;
    _detecting = true;
    _resolving = false;
    _locationDenied = false;
    _issue = LocationIssue.none;
    _tag = LocationTag.detected;
    _locationSelected = false;
    _locTitle = '';
    _locSubtitle = '';
    _suggestions = const [];
    _searchError = null;
    _session = null;
  }

  /// Call when Screen 6 opens.
  Future<void> beginDetection() async {
    if (_locTitle.isNotEmpty) {
      // Coming back to this screen: keep what the user already chose.
      _detecting = false;
      notifyListeners();
      return;
    }
    _detecting = true;
    _locationDenied = false;
    _issue = LocationIssue.none;
    notifyListeners();

    final LocationResult r = await _loc.locate();
    if (_disposed) return;
    // The user searched and picked an address while we were waiting for GPS:
    // keep their choice.
    if (_locTitle.isNotEmpty) return;

    final LatLng? p = r.position;
    if (p == null) {
      // No real location: do NOT fake an address from the fallback pin.
      _issue = r.issue;
      _locationDenied = true;
      _tag = LocationTag.manual;
      _locTitle = '';
      _locSubtitle = '';
      _locationSelected = false;
      _detecting = false;
      notifyListeners();
      return;
    }
    _center = p;
    _tag = LocationTag.detected;
    _moveSeq++;
    _detecting = false;
    notifyListeners();
    await _resolve(_center);
  }

  Future<void> _resolve(LatLng p) async {
    final int token = ++_geoToken;
    _resolving = true;
    notifyListeners();
    PlaceAddress a;
    try {
      a = await _places.reverseGeocode(p);
    } catch (_) {
      a = PlaceAddress(
        'Pinned location',
        '${p.latitude.toStringAsFixed(5)}, ${p.longitude.toStringAsFixed(5)}',
      );
    }
    if (_disposed || token != _geoToken) return;
    _locTitle = a.title;
    _locSubtitle = a.subtitle;
    _resolving = false;
    notifyListeners();
  }

  /// The user moved the map under the pin.
  void pinMoved(LatLng p) {
    if (needsSearch) return; // must search first, no random pins
    _center = p;
    _tag = LocationTag.adjusted;
    _locationSelected = false;
    _resolve(p);
  }

  Future<void> recenter() async {
    _geoToken++;
    _locTitle = '';
    _locSubtitle = '';
    _locationSelected = false;
    await beginDetection();
  }

  void selectLocation() {
    _locationSelected = true;
    notifyListeners();
  }

  // ---- address search (Places Autocomplete) ----
  Future<void> search(String q) async {
    final String query = q.trim();
    if (query.length < 3) return clearSearch();
    _session ??= _places.newSession();
    final int mine = ++_searchSeq;
    try {
      final r = await _places.autocomplete(query,
          session: _session!, near: _center);
      if (mine != _searchSeq) return;
      _suggestions = r;
      _searchError = null;
    } catch (_) {
      if (mine != _searchSeq) return;
      _suggestions = const [];
      _searchError =
      "Couldn't search right now. Move the map to set your location.";
    }
    notifyListeners();
  }

  void clearSearch() {
    _searchSeq++;
    _suggestions = const [];
    _searchError = null;
    notifyListeners();
  }

  Future<void> pickSuggestion(PlaceSuggestion s) async {
    final String session = _session ?? _places.newSession();
    _session = null; // a pick ends the billing session
    _searchSeq++;
    _suggestions = const [];
    _searchError = null;
    _geoToken++;
    _detecting = false;
    _resolving = true;
    notifyListeners();
    try {
      _center = await _places.placeLatLng(s.placeId, session);
      _locTitle = s.primary;
      _locSubtitle = s.secondary;
      _tag = LocationTag.searched;
      _locationSelected = false;
      _moveSeq++;
    } catch (_) {
      _searchError = "Couldn't load that address. Please try another.";
    }
    _resolving = false;
    notifyListeners();
  }

  // ------------------------------------------------------------------
  // Photos (Screen 7): charger / station pictures
  // ------------------------------------------------------------------
  static const int maxPhotos = 6;
  final List<String> _photos = [];

  List<String> get photos => List.unmodifiable(_photos);
  bool get hasPhotos => _photos.isNotEmpty;
  bool get canAddPhotos => _photos.length < maxPhotos;
  int get photoSlotsLeft => maxPhotos - _photos.length;

  void addPhotos(List<String> paths) {
    for (final String p in paths) {
      if (_photos.length >= maxPhotos) break;
      if (!_photos.contains(p)) _photos.add(p);
    }
    notifyListeners();
  }

  void removePhoto(String path) {
    if (_photos.remove(path)) notifyListeners();
  }

  // ------------------------------------------------------------------
  // Success (Screen 8): "Yes, notify me"
  // ------------------------------------------------------------------
  bool _notifyMe = false;
  bool _submitting = false;

  bool get notifyMe => _notifyMe;
  bool get submitting => _submitting;

  HostRegistration _buildRegistration() => HostRegistration(
    phone: phoneE164,
    role: _role.name,
    property: _property?.name,
    facility: _facility?.name,
    charger: _facility == FacilityType.ev ? _charger?.name : null,
    lat: _center.latitude,
    lng: _center.longitude,
    addressTitle: _locTitle,
    addressSubtitle: _locSubtitle,
    notifyMe: true,
  );

  /// Saves the registration with notifyMe = true.
  /// Returns true on success, false if the service failed (user can retry).
  Future<bool> submitNotifyMe() async {
    if (_submitting || _notifyMe) return _notifyMe;
    _submitting = true;
    notifyListeners();
    try {
      await _registration.submit(_buildRegistration());
      _notifyMe = true;
      _submitting = false;
      notifyListeners();
      return true;
    } catch (_) {
      _submitting = false;
      notifyListeners();
      return false;
    }
  }
}