import 'dart:async';
import 'dart:math' as math;
import 'package:flutter_compass/flutter_compass.dart';
import 'package:powerbunkhost/features/charge/charge_map_layer.dart';
import 'package:powerbunkhost/features/charge/charge_models.dart';
import 'package:powerbunkhost/features/charge/map_clustering.dart';
import 'package:powerbunkhost/features/charge/charge_filters.dart';
import 'package:powerbunkhost/features/charge/filters_sheet.dart';
import 'package:powerbunkhost/features/charge/charge_search_bar.dart';
import 'package:powerbunkhost/services/support_launcher.dart';
import 'package:powerbunkhost/features/charge/charge_search_dropdown.dart';
import 'package:powerbunkhost/features/charge/charge_drawer.dart';
import 'package:powerbunkhost/features/charge/charge_sheet.dart';
import 'package:powerbunkhost/features/charge/charge_widgets.dart';
import 'package:powerbunkhost/models/saved_charger.dart';
import 'package:powerbunkhost/models/vehicle.dart';
import 'package:powerbunkhost/services/report_repository.dart';
import 'package:powerbunkhost/services/saved_repository.dart';
import 'package:powerbunkhost/services/user_repository.dart';
import 'package:powerbunkhost/services/vehicle_repository.dart';
import 'package:powerbunkhost/models/charge_request.dart';
import 'package:powerbunkhost/screens/request_screens.dart';
import 'package:powerbunkhost/screens/street_view_screen.dart';
import 'package:powerbunkhost/services/ocm_service.dart';
import 'package:powerbunkhost/services/public_charger_repository.dart';
import 'package:powerbunkhost/services/request_repository.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:powerbunkhost/screens/add_vehicle_screen.dart';
import 'package:powerbunkhost/screens/vehicles_screen.dart';
import 'package:powerbunkhost/widgets/report_sheet.dart';
import 'package:powerbunkhost/widgets/save_tag_sheet.dart';
import 'package:powerbunkhost/widgets/saved_widgets.dart';
import 'package:share_plus/share_plus.dart';
import 'package:powerbunkhost/services/routes_service.dart';
import 'package:powerbunkhost/services/search_history.dart';
import 'package:powerbunkhost/widgets/compass_icon.dart';
import 'package:powerbunkhost/widgets/map_controls.dart';
import 'package:powerbunkhost/widgets/me_marker.dart';
import 'package:powerbunkhost/features/charge/station_callout.dart';
import 'package:powerbunkhost/features/charge/route_cards.dart';
import 'package:powerbunkhost/features/charge/trip_logic.dart';
import 'package:powerbunkhost/features/charge/trip_panel.dart';
import 'package:powerbunkhost/features/tour/tour_overlay.dart';
import 'package:powerbunkhost/features/tour/tour_steps.dart';
import 'package:powerbunkhost/features/tour/tour_store.dart';
import 'package:powerbunkhost/features/voice/voice_card.dart';
import 'package:powerbunkhost/features/voice/voice_command.dart';
import 'package:powerbunkhost/features/voice/voice_link.dart';
import 'package:powerbunkhost/services/google_ev_service.dart';
import 'package:powerbunkhost/services/engagement_repository.dart';
import 'package:powerbunkhost/services/search_intent.dart';
import 'package:powerbunkhost/widgets/station_card.dart';
import 'package:powerbunkhost/widgets/station_photos.dart';
import 'package:powerbunkhost/widgets/pb_motion.dart';
import 'package:powerbunkhost/widgets/station_pin.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/map_style.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/models/charger.dart';
import 'package:powerbunkhost/models/home_data.dart';
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/services/location_service.dart';
import 'package:powerbunkhost/services/places_service.dart';
import 'package:powerbunkhost/services/station_index.dart';
import 'package:powerbunkhost/services/station_photo_service.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:url_launcher/url_launcher.dart';

/// Charge tab: full-screen map with the host's chargers and the public
/// stations in the visible area (from StationIndex), a floating search bar
/// (typing, recent searches, voice), map controls (layers, compass / north
/// lock, locate), a draggable "Chargers nearby" sheet sorted nearest to
/// farthest, and in-app driving routes.
///
/// The drawing parts live in lib/features/charge/. This file keeps the logic.
class ChargeTab extends StatefulWidget {
  const ChargeTab({
    super.key,
    required this.data,
    required this.focus,
    required this.onAdd,
    required this.onEdit,
    required this.onBell,
    required this.onProfile,
    this.onVoice,
    this.onShare,
    this.active = true,
  });

  /// False while the Host screen is shown on top (Back then belongs there).
  final bool active;

  final HomeData data;

  /// Set to a charger id (from the Host tab) to fly the map to that charger.
  final ValueListenable<String?> focus;
  final VoidCallback onAdd;
  final void Function(Charger) onEdit;
  final VoidCallback onBell;
  final VoidCallback onProfile;

  /// Voice commands that are not about the map: the dashboard runs them.
  final ValueChanged<VoiceAction>? onVoice;

  /// "Share my charger" on the welcome card: opens the Host side.
  final VoidCallback? onShare;

  @override
  State<ChargeTab> createState() => _ChargeTabState();
}

class _ChargeTabState extends State<ChargeTab> {
  static const LatLng _fallback = LatLng(13.0002, 80.2668); // Chennai
  static const double _locateZoom = 17.5;

  /// Rows in the Chargers sheet, and pins drawn on the map.
  static const int _listLimit = 50;
  static const int _pinCap = 200;

  /// Below this zoom, close stations merge into numbered bubbles.
  static const double _clusterBelowZoom =
      13; // pins 48 px apart merge up to city zoom (M4)

  final PlacesService _places = PlacesService();
  final RoutesService _routes = RoutesService();
  final LocationService _loc = LocationService();
  final SearchHistory _history = SearchHistory();
  final SpeechToText _speech = SpeechToText();
  final TextEditingController _search = TextEditingController();
  ChargeFilters _filters = const ChargeFilters(); // what the chips set

  /// The chip filters plus the active vehicle's plugs: what the map uses.
  ChargeFilters get _f =>
      _filters.plugs != null ? _filters : _filters.withPlugs(_vehicle?.plugs);
  StreamSubscription<List<Vehicle>>? _vehicleSub;
  List<Vehicle> _vehicles = const [];
  Vehicle? get _vehicle {
    for (final Vehicle v in _vehicles) {
      if (v.active) return v;
    }
    return null;
  }

  final FocusNode _searchFocus = FocusNode();
  final ValueNotifier<double> _extent = ValueNotifier<double>(0.1);
  final ValueNotifier<double> _bearing = ValueNotifier<double>(0);
  late final StationIndex _index;
  late final SavedRepository _savedRepo;
  late final ReportRepository _reportRepo;
  late final OcmService _ocm;
  StreamSubscription<List<Station>>? _pubSub;
  StreamSubscription<Set<String>>? _blockSub;
  List<Station> _publicNow = const [];
  Set<String> _blocked = const {};

  /// Hosts' chargers on the map, without the hosts this driver blocked.
  void _showPublic() => _index.setPowerbunk([
    for (final Station x in _publicNow)
      if (!_blocked.contains(x.hostUid)) x,
  ]);
  StreamSubscription<List<ChargeRequest>>? _myReqSub;

  /// The driver's request that is still waiting or accepted (one at a time).
  ChargeRequest? _openRequest;
  StreamSubscription<List<SavedCharger>>? _savedSub;
  Map<String, SavedCharger> _saved = const {};
  bool _showSaved = false;

  GoogleMapController? _map;
  CameraPosition _cam = const CameraPosition(target: _fallback, zoom: 13);
  LatLng? _me;
  bool _located = false; // first location attempt finished
  bool _framed = false; // the home view was shown once

  /// How far the home view reaches around me, in km. 0 = the camera is
  /// somewhere else (moved by hand, on a charger, on a trip).
  double _homeKm = 0;
  Timer? _debounce;
  List<PlaceSuggestion> _matches = const [];
  List<String> _recents = const [];
  String? _session;
  int _seq = 0;
  bool _searching = false;
  String? _selectedId;

  // Trip: a searched place turns the search bar into From / To.
  // _dest != null = trip mode.
  TripPoint _from = const TripPoint.me();
  TripPoint? _dest;
  List<TripPoint> _via = const []; // charging stops, in order
  static const int _maxStops = 3;
  _Edit _editing = _Edit.none; // a trip field being changed via search
  int _editIndex = 0;
  String? _operatorOnly; // "Tata Power" picked up from a search
  bool _routeFailed = false;

  // Driving route (in-app).
  RouteResult? _route;
  bool _routeLoading = false;
  int _routeSeq = 0;

  // The routes to choose from, fastest first. They stay while the trip has
  // stops, so the trip keeps to the picked road.
  List<RouteResult> _options = const [];
  int _picked = 0;
  bool _pickedByHand = false;
  DateTime _optionsAt = DateTime(0);

  /// Google gives alternatives only for a trip without stops.
  bool get _choosing => _via.isEmpty && _options.length > 1;
  Object? _alongKey;
  Map<RouteResult, List<NearItem>> _alongCache = Map.identity();
  Object? _nearKey;
  List<NearItem> _nearCache = const [];
  final DraggableScrollableController _sheetCtl =
      DraggableScrollableController();
  ScrollController? _sheetScroll;
  late final GoogleEvService _googleEv;
  late final EngagementRepository _engage;

  // Public stations in the visible map area.
  List<StationHit> _stations = const [];
  bool _stationsLoading = true;
  bool _stationsError = false;
  int _stationSeq = 0;
  LatLngBounds? _bounds; // what the map shows right now
  Timer? _idleTimer;
  LatLng? _origin; // centre of the last station search
  bool _originIsMe = false;
  StationHit? _pickedStation;
  BitmapDescriptor? _stationIcon;
  final Map<String, BitmapDescriptor> _pins = {}; // see _loadPins
  bool _pinsDark = PbPalette.isDark; // the theme the pins were drawn for

  // The picked charger's card floats over the map, right above its pin.
  final ValueNotifier<int> _camTick = ValueNotifier<int>(0);
  late final Listenable _camOrSheet = Listenable.merge([_camTick, _extent]);
  final GlobalKey _chromeKey = GlobalKey(); // search bar + filter row
  final GlobalKey _filterKey = GlobalKey();
  final GlobalKey _barKey = GlobalKey(); // search bar or trip panel only (M2)
  final GlobalKey _profileKey = GlobalKey(); // these two: for the tips
  final GlobalKey _calloutKey = GlobalKey();
  double _barBottom = 100; // the open drawer's list starts below the bar
  bool _drawerOpen = false; // the drawer is full screen, not the map
  StationHit? _calloutFor; // what the card shows (kept while it fades out)
  String? _landedId; // the camera reached this charger: pop its card
  bool _detailOpen = false; // full details are up in the drawer
  String? _photosFor; // details opened once: its photos may load (they cost)
  int _flySeq = 0;
  Offset _pinFix = Offset.zero; // our maths vs where the map drew the pin
  Size _mapSize = Size.zero;
  List<MapCluster> _clusters = const [];
  Set<String> _inCluster = const {};
  final Map<int, BitmapDescriptor> _clusterIcons = {};

  // Voice search.
  bool _listening = false;
  bool _speechReady = false;
  String? _localeId;

  MapType _mapType = MapType.normal;
  bool _traffic = false;

  /// Map padding (bottom) so Google's logo stays above the closed drawer.
  double get _closedPx => ChargeDrawer.closedHeight(context, _cardsPx);

  /// What makes the closed drawer higher: the route cards, or the first
  /// chargers of the list.
  double get _cardsPx => _choosing
      ? RouteCards.height(context)
      : _dest == null
      ? ChargeNearPreview.height(context, _mapSize.height)
      : 0;

  /// With a charger picked, the closed drawer is a slim bar for its details:
  /// its card is on the map already. The map's own padding stays, so the map
  /// doesn't jump when a charger is picked or let go.
  double get _drawerExtra =>
      _dest == null && _pickedStation != null ? 0 : _cardsPx;

  // Live sensors.
  StreamSubscription<Position>? _posSub;
  StreamSubscription<CompassEvent>? _compassSub;
  bool _sensorsOn = false;
  double? _heading; // smoothed phone heading, 0..360
  double _sx = 0, _sy = 0;
  DateTime _lastTick = DateTime.fromMillisecondsSinceEpoch(0);

  FollowMode _follow = FollowMode.free;
  bool _northLock = false;

  BitmapDescriptor? _dotIcon;
  BitmapDescriptor? _beamIcon;

  @override
  void initState() {
    super.initState();
    _index = context.read<StationIndex>();
    _index.revision.addListener(_onIndexChanged);
    _savedRepo = context.read<SavedRepository>();
    _reportRepo = context.read<ReportRepository>();
    _ocm = context.read<OcmService>();
    _googleEv = context.read<GoogleEvService>();
    _engage = context.read<EngagementRepository>();
    final String? me = FirebaseAuth.instance.currentUser?.uid;
    // Other hosts' live chargers join the map as "Powerbunk" stations.
    _pubSub = context.read<PublicChargerRepository>().watch().listen((list) {
      _publicNow = [
        for (final Station x in list)
          if (x.hostUid != me) x,
      ];
      _showPublic();
    }, onError: (Object e) => debugPrint('[public] $e'));
    if (me != null) {
      _blockSub = context.read<UserRepository>().watchBlocked(me).listen((ids) {
        _blocked = ids;
        _showPublic();
      }, onError: (Object e) => debugPrint('[blocked] $e'));
    }
    _myReqSub = context.read<RequestRepository>().watchMine().listen((list) {
      if (!mounted) return;
      ChargeRequest? open;
      for (final ChargeRequest r in list) {
        if (r.isOpen) {
          open = r;
          break;
        }
      }
      setState(() => _openRequest = open);
    }, onError: (Object e) => debugPrint('[requests] $e'));
    _savedSub = _savedRepo.watch().listen((list) {
      if (!mounted) return;
      setState(() => _saved = {for (final s in list) s.stationId: s});
    }, onError: (Object e) => debugPrint('[saved] $e'));
    _vehicleSub = context.read<VehicleRepository>().watch().listen((list) {
      if (!mounted) return;
      setState(() => _vehicles = list);
      _autoPick();
      _rebuildClusters();
      _widenHome();
    }, onError: (Object e) => debugPrint('[vehicles] $e'));
    widget.focus.addListener(_onFocus);
    _searchFocus.addListener(_onSearchFocus);
    _history.load().then((r) {
      if (mounted) setState(() => _recents = r);
    });
    buildMeMarkerIcon(beam: false).then((i) {
      if (mounted) setState(() => _dotIcon = i);
    });
    buildMeMarkerIcon(beam: true).then((i) {
      if (mounted) setState(() => _beamIcon = i);
    });
    _loadPins();
    TourLauncher.driver = _replayTour;
    final Future<void> located = _locate().then(_afterFirstLocate);
    _listenIfAsked(located);
  }

  @override
  void didUpdateWidget(ChargeTab old) {
    super.didUpdateWidget(old);
    // Back from the Host screen with nothing open here.
    if (widget.active && !old.active && _isHome) _goHome();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Hidden tabs in the IndexedStack get TickerMode false: stop sensors.
    if (TickerMode.valuesOf(context).enabled) {
      _startSensors();
    } else {
      _stopSensors();
    }
  }

  @override
  void dispose() {
    if (TourLauncher.driver == _replayTour) TourLauncher.driver = null;
    _tourStarter.stop();
    widget.focus.removeListener(_onFocus);
    _searchFocus.removeListener(_onSearchFocus);
    _stopSensors();
    _savedSub?.cancel();
    _vehicleSub?.cancel();
    _pubSub?.cancel();
    _blockSub?.cancel();
    _myReqSub?.cancel();
    _sheetCtl.dispose();
    _camTick.dispose();
    _idleTimer?.cancel();
    _drawTimer?.cancel();
    _index.revision.removeListener(_onIndexChanged);
    _speech.cancel();
    _debounce?.cancel();
    _search.dispose();
    _searchFocus.dispose();
    _extent.dispose();
    _bearing.dispose();
    super.dispose();
  }

  /// Vehicle tray: makes [id] the active vehicle (null = any vehicle).
  Future<void> _pickVehicle(String? id) async {
    try {
      await context.read<VehicleRepository>().setActive(id);
    } catch (e) {
      debugPrint('[vehicles] switch failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Couldn't switch vehicle. Check your connection."),
          ),
        );
      }
    }
  }

  void _onSearchFocus() {
    if (mounted) setState(() {});
  }

  // ---------- sensors ----------

  void _startSensors() {
    if (_sensorsOn) return;
    _sensorsOn = true;
    _compassSub = FlutterCompass.events?.listen(_onCompass, onError: (_) {});
    if (_me != null) _startPosition();
  }

  void _stopSensors() {
    _sensorsOn = false;
    _compassSub?.cancel();
    _compassSub = null;
    _posSub?.cancel();
    _posSub = null;
  }

  void _startPosition() {
    _posSub?.cancel();
    _posSub =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 3,
          ),
        ).listen((p) {
          if (!mounted) return;
          setState(() => _me = LatLng(p.latitude, p.longitude));
          _followCamera();
        }, onError: (_) {});
  }

  double _diff(double a, double b) => (((a - b + 540) % 360) - 180).abs();

  void _onCompass(CompassEvent e) {
    final double? h = e.heading;
    if (h == null) return;
    final double r = h * math.pi / 180;
    if (_heading == null) {
      _sx = math.sin(r);
      _sy = math.cos(r);
    } else {
      _sx = _sx * 0.75 + math.sin(r) * 0.25;
      _sy = _sy * 0.75 + math.cos(r) * 0.25;
    }
    final double d = (math.atan2(_sx, _sy) * 180 / math.pi + 360) % 360;
    final double? prev = _heading;
    _heading = d;

    final DateTime now = DateTime.now();
    if (prev != null && now.difference(_lastTick).inMilliseconds < 100) return;
    if (prev != null && _diff(prev, d) < 3) return;
    _lastTick = now;

    if (_follow == FollowMode.heading) _followCamera();
    if (mounted && _me != null) setState(() {});
  }

  /// Keeps the camera on my dot (and turned to my heading in heading mode).
  void _followCamera() {
    final GoogleMapController? m = _map;
    final LatLng? me = _me;
    if (m == null || me == null || _follow == FollowMode.free) return;
    double bearing = 0;
    if (!_northLock) {
      bearing = (_follow == FollowMode.heading && _heading != null)
          ? _heading!
          : _cam.bearing;
    }
    m.moveCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: me, zoom: _cam.zoom, bearing: bearing),
      ),
    );
  }

  // ---------- location + camera ----------

  Future<LocationResult> _locate({bool ask = true}) async {
    final LocationResult r = await _loc.locate(ask: ask);
    if (mounted && r.position != null) {
      setState(() => _me = r.position);
      if (_sensorsOn) _startPosition();
    }
    return r;
  }

  /// Runs once, right after the app asks for my location:
  /// shows the home view and loads the stations around it.
  /// Without a location, it uses central Chennai instead.
  Future<void> _afterFirstLocate(LocationResult r) async {
    if (!mounted) return;
    if (r.position == null) _explain(r.issue);
    _located = true;
    _frameIfReady();
    _loadStations(r.position ?? _fallback, isMe: r.position != null);
    _loadGoogleEv(r.position ?? _fallback);
    _armTour(r.issue);
  }

  /// Google's EV stations around [p]: adds missing ones and live
  /// availability to ones we already have (matched within 80 m).
  Future<void> _loadGoogleEv(LatLng p) async {
    final List<Station>? g = await _googleEv.near(p);
    if (g == null || g.isEmpty || !mounted) return;
    final List<Station> add = [];
    for (final Station s in g) {
      final List<StationHit> near = _index.nearest(s.lat, s.lng, limit: 1);
      if (near.isNotEmpty &&
          near.first.km < 0.08 &&
          !near.first.station.isGoogle) {
        if (s.freeNow != null || s.rating != null || s.openNow != null) {
          add.add(near.first.station.withGoogle(s));
        }
      } else {
        add.add(s);
      }
    }
    _index.addArea(add);
  }

  bool _valid(Charger c) => isValidCharger(c);

  void _frameIfReady() {
    if (_framed || _map == null || !_located || !_isHome) return;
    _showHome();
  }

  /// Nothing is open: no trip, no charger, no search.
  bool get _isHome =>
      _dest == null &&
      _pickedStation == null &&
      _selectedId == null &&
      _editing == _Edit.none &&
      _search.text.isEmpty;

  /// Back to the home map: my location, zoomed out until a few chargers
  /// are in view.
  Future<void> _goHome() async {
    setState(() => _follow = FollowMode.free);
    // The map gets its home padding first.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || !_isHome) return;
    _showHome();
    if (_me != null) return;
    // Location may have been turned on since. Don't ask again here.
    final LocationResult r = await _locate(ask: false);
    if (mounted && r.position != null && _homeKm > 0) _showHome();
  }

  void _showHome() {
    _homeKm = _homeRadius();
    _frame(_me ?? _fallback, _homeKm);
  }

  double _homeRadius() {
    // Until the stations file is in, a few extras would zoom out too far.
    if (!_index.hasFile) return homeRadiusKm(const []);
    final LatLng c = _me ?? _fallback;
    final List<StationHit> all = _index.nearest(
      c.latitude,
      c.longitude,
      limit: 1000000,
    );
    final List<double> km = [
      for (final StationHit h
          in all
              .where((h) => _f.matchesStation(h.station) && _opOk(h.station))
              .take(5))
        h.km,
    ];
    // Filters that match nothing anywhere: show the chargers there are.
    return homeRadiusKm(
      km.isNotEmpty ? km : [for (final h in all.take(5)) h.km],
    );
  }

  /// Still on the home view, but the stations or filters changed: zoom out
  /// further if too few chargers are left in view.
  void _widenHome() {
    if (_homeKm <= 0 || !_isHome) return;
    if (_homeRadius() > _homeKm * 1.05) _showHome();
  }

  /// Zooms the map so everything within [km] of [c] is visible.
  Future<void> _frame(LatLng c, double km) async {
    final GoogleMapController? m = _map;
    if (m == null) return;
    final double dLat = km / 111.0;
    final double dLng = km / (111.0 * math.cos(c.latitude * math.pi / 180));
    try {
      await m.animateCamera(
        CameraUpdate.newLatLngBounds(
          LatLngBounds(
            southwest: LatLng(c.latitude - dLat, c.longitude - dLng),
            northeast: LatLng(c.latitude + dLat, c.longitude + dLng),
          ),
          24,
        ),
      );
      _framed = true;
    } catch (_) {}
  }

  /// Zooms the map to show a whole list of points (used for routes).
  Future<void> _fitPoints(List<LatLng> pts) async {
    final GoogleMapController? m = _map;
    if (m == null || pts.length < 2) return;
    double minLat = pts.first.latitude, maxLat = minLat;
    double minLng = pts.first.longitude, maxLng = minLng;
    for (final LatLng p in pts) {
      minLat = math.min(minLat, p.latitude);
      maxLat = math.max(maxLat, p.latitude);
      minLng = math.min(minLng, p.longitude);
      maxLng = math.max(maxLng, p.longitude);
    }
    if (minLat == maxLat && minLng == maxLng) return;
    try {
      await m.animateCamera(
        CameraUpdate.newLatLngBounds(
          LatLngBounds(
            southwest: LatLng(minLat, minLng),
            northeast: LatLng(maxLat, maxLng),
          ),
          70,
        ),
      );
    } catch (_) {}
  }

  // ---------- stations ----------

  /// Shows stations for the area around [center]. The data is already in
  /// memory (StationIndex), so this only waits for the first download.
  Future<void> _loadStations(LatLng center, {required bool isMe}) async {
    final int mine = ++_stationSeq;
    setState(() {
      _stationsLoading = true;
      _stationsError = false;
      _origin = center;
      _originIsMe = isMe;
    });
    try {
      await _index.init();
      if (!_index.isReady) await _index.refresh(); // retry the network
      if (!mounted || mine != _stationSeq) return;
      if (!_index.isReady) throw 'no station data';
      await _refreshVisible();
    } catch (e) {
      debugPrint('[stations] load failed: $e');
      if (!mounted || mine != _stationSeq) return;
      setState(() {
        _stationsLoading = false;
        _stationsError = true;
      });
    }
  }

  void _onIndexChanged() {
    _widenHome();
    _autoPick();
    _refreshVisible();
  }

  /// Reads the visible map box and lists every station inside it,
  /// nearest to the map centre first.
  Future<void> _refreshVisible() async {
    final GoogleMapController? m = _map;
    if (!_index.isReady || m == null) return;
    final LatLngBounds b;
    try {
      b = await m.getVisibleRegion();
    } catch (_) {
      return;
    }
    if (!mounted) return;
    final LatLng c = _cam.target;
    final List<StationHit> hits = _index.nearest(
      c.latitude,
      c.longitude,
      limit: 1000000,
      south: b.southwest.latitude,
      west: b.southwest.longitude,
      north: b.northeast.latitude,
      east: b.northeast.longitude,
    );
    final LatLng? me = _me;
    setState(() {
      _bounds = b;
      _stations = hits;
      _origin = c;
      _originIsMe =
          me != null &&
          Geolocator.distanceBetween(
                me.latitude,
                me.longitude,
                c.latitude,
                c.longitude,
              ) <
              300;
      _stationsLoading = false;
      _stationsError = false;
    });
    _rebuildClusters();
    _fetchArea(b);
  }

  /// Areas outside the stations file (e.g. a search for "Pondicherry"):
  /// ask Open Charge Map live. The index then refreshes the map by itself.
  Future<void> _fetchArea(LatLngBounds b) async {
    final double lat = (b.northeast.latitude + b.southwest.latitude) / 2;
    final double lng = (b.northeast.longitude + b.southwest.longitude) / 2;
    context.read<PublicChargerRepository>().near(lat, lng);
    if (!_ocm.enabled || _cam.zoom < 9) return;
    final double radius =
        Geolocator.distanceBetween(
          lat,
          lng,
          b.northeast.latitude,
          b.northeast.longitude,
        ) /
        1000;
    final List<Station>? found = await _ocm.area(lat, lng, radius);
    if (found != null && found.isNotEmpty) _index.addArea(found);
  }

  /// Groups close stations into bubbles when the map is zoomed far out.
  /// Bubbles that would touch are merged, so zooming out ends in fewer,
  /// bigger bubbles (see map_clustering.dart).
  Future<void> _rebuildClusters() async {
    // A trip shows its own short list of pins: no bubbles.
    final bool on =
        _dest == null && _cam.zoom < _clusterBelowZoom && _stations.length > 1;
    if (!on) {
      if (_clusters.isNotEmpty && mounted) {
        setState(() {
          _clusters = const [];
          _inCluster = const {};
        });
      }
      return;
    }
    final ClusterResult r = clusterStations([
      for (final StationHit h in _stations)
        if (!_f.active || _f.matchesStation(h.station)) h,
    ], _cam.zoom);
    final List<MapCluster> out = r.clusters;
    final Set<String> ids = r.memberIds;
    for (final MapCluster c in out) {
      _clusterIcons[c.count] ??= await buildClusterIcon(c.count);
    }
    if (!mounted) return;
    setState(() {
      _clusters = out;
      _inCluster = ids;
    });
  }

  /// The map stopped moving: wait a moment, then refresh the visible list.
  void _onIdle() {
    if (_calloutFor != null) _calibrate();
    _idleTimer?.cancel();
    _idleTimer = Timer(const Duration(milliseconds: 250), _refreshVisible);
  }

  /// A charger was picked (pin, list or search): the drawer drops, the
  /// camera flies to it, then its card pops up next to the pin.
  void _pickStation(StationHit h, {bool log = true}) {
    final bool same = _pickedStation?.station.id == h.station.id;
    _homeKm = 0;
    setState(() {
      _pickedStation = h;
      _selectedId = h.station.id;
      _follow = FollowMode.free;
      _detailOpen = false;
      if (!same) _landedId = null;
    });
    if (log) _engage.log(h.station, 'view');
    _sheetToTop();
    _closeDrawer();
    final int seq = ++_flySeq;
    // A search keyboard is closing: the map grows back first.
    final bool kb = View.of(context).viewInsets.bottom > 0;
    Future<void>.delayed(
      kb ? const Duration(milliseconds: 350) : Duration.zero,
    ).then((_) => WidgetsBinding.instance.endOfFrame).then((_) => _flyTo(seq));
  }

  /// One smooth camera move that lands the pin in the open part of the
  /// map, centred, with room above it for the card.
  Future<void> _flyTo(int seq) async {
    final GoogleMapController? m = _map;
    final StationHit? h = _pickedStation;
    if (!mounted || seq != _flySeq || m == null || h == null) return;
    if (_mapSize.isEmpty) return;
    final double zoom = math.max(_cam.zoom, 15.5);
    final double y = math.min(
      _chromeBottom() + kCalloutRoom + kSelectedPinHeight,
      _mapSize.height - _closedPx - 28, // just above the closed drawer
    );
    final LatLng target = cameraTargetFor(
      LatLng(h.station.lat, h.station.lng),
      Offset(_mapSize.width / 2, y),
      zoom: zoom,
      bearing: _cam.bearing,
      centre: _mapCentre,
    );
    final Duration d = Duration(
      milliseconds: (zoom - _cam.zoom).abs() > 3 ? 900 : 650,
    );
    await m.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: target, zoom: zoom, bearing: _cam.bearing),
      ),
      duration: d,
    );
    await Future<void>.delayed(d);
    if (!mounted || seq != _flySeq) return;
    if (_pickedStation?.station.id != h.station.id) return;
    setState(() {
      _calloutFor = _pickedStation;
      _landedId = h.station.id;
    });
    _calibrate();
  }

  /// Unpicks the charger: its card fades and the map stays.
  void _clearPick() {
    setState(() {
      _pickedStation = null;
      _selectedId = null;
      _detailOpen = false;
    });
    _closeDrawer();
  }

  /// A tap on the card: the full details in the drawer.
  void _openDetails() {
    _showDetails();
    _openDrawer();
  }

  void _showDetails() => setState(() {
    _detailOpen = true;
    _photosFor = _pickedStation?.station.id;
  });

  /// Back to the map, with the charger still picked and its card on the pin.
  void _closeDetails() {
    setState(() => _detailOpen = false);
    _sheetToTop();
    _closeDrawer();
  }

  /// The charger pins: plain, free now, all in use, picked, and trip stops 1..3.
  Future<void> _loadPins() async {
    _pinsDark = PbPalette.isDark;
    final Map<String, BitmapDescriptor> m = {
      'n': await buildStationPinIcon(),
      'f': await buildStationPinIcon(free: true),
      'b': await buildStationPinIcon(busy: true),
      'sn': await buildStationPinIcon(selected: true),
      'sf': await buildStationPinIcon(selected: true, free: true),
      for (int i = 1; i <= _maxStops; i++) ...{
        'stop$i': await buildStationPinIcon(stop: i),
        'sstop$i': await buildStationPinIcon(stop: i, selected: true),
      },
    };
    if (!mounted) return;
    setState(() {
      _pins.addAll(m);
      _stationIcon = m['n'];
    });
  }

  BitmapDescriptor? _iconFor(StationHit h) {
    final String id = h.station.id;
    final String sel = id == _pickedStation?.station.id ? 's' : '';
    final int stop = _via.indexWhere((v) => v.stationId == id);
    if (stop >= 0) return _pins['${sel}stop${stop + 1}'];
    final bool free = (h.station.freeNow ?? 0) > 0;
    if (sel.isEmpty && !free && h.station.isFull) return _pins['b'];
    return _pins['$sel${free ? 'f' : 'n'}'];
  }

  double get _padTop => _dest != null ? 150.0 + 50.0 * _via.length : 110;

  /// Middle of the map's padded area: where the camera target is drawn.
  Offset get _mapCentre {
    final double h = _mapSize.height;
    final double bottom = _closedPx;
    return Offset(_mapSize.width / 2, _padTop + (h - _padTop - bottom) / 2);
  }

  /// Bottom edge of the search bar (or trip panel) and filter row.
  double _chromeBottom() {
    final RenderObject? r = _chromeKey.currentContext?.findRenderObject();
    final double top = MediaQuery.paddingOf(context).top + 12;
    return r is RenderBox && r.hasSize ? top + r.size.height : top + 150;
  }

  // The route line, built once per route instead of on every rebuild, so
  // the map plugin doesn't re-send the same polyline each frame. (N4)
  Object? _linesFor;
  Set<Polyline> _lines = const {};
  Set<Polyline> _routeLines() {
    final Object key = (_route, _drawn, _choosing, _options, PbPalette.isDark);
    if (key != _linesFor) {
      _linesFor = key;
      _lines = buildRoutePolylines(
        _route,
        drawn: _drawn,
        others: [
          if (_choosing)
            for (final RouteResult r in _options)
              if (!identical(r, _route)) r,
        ],
        onPick: (r) => _pickRoute(_options.indexOf(r)),
      );
    }
    return _lines;
  }

  // A new route draws itself from start to finish in a few steps (each step
  // sends the line to the map again, so not on every frame).
  double _drawn = 1;
  Timer? _drawTimer;
  static const int _drawSteps = 14;

  void _drawRoute() {
    _drawTimer?.cancel();
    if (pbReduceMotion(context)) {
      _drawn = 1;
      return;
    }
    int step = 1;
    _drawn = step / _drawSteps;
    _drawTimer = Timer.periodic(const Duration(milliseconds: 50), (t) {
      step++;
      if (!mounted || step >= _drawSteps) t.cancel();
      if (mounted) setState(() => _drawn = math.min(1, step / _drawSteps));
    });
  }

  /// Where the search bar, trip panel or filter chips end: the list of the open drawer
  /// starts below it. (M2)
  void _measureBar(BuildContext mapContext) {
    final RenderObject? r =
        ((_detailOpen ? null : _filterKey.currentContext) ??
                _barKey.currentContext)
            ?.findRenderObject();
    final RenderObject? map = mapContext.findRenderObject();
    if (r is! RenderBox || !r.hasSize || map is! RenderBox) return;
    final double y = r.localToGlobal(Offset(0, r.size.height), ancestor: map).dy;
    if ((y - _barBottom).abs() > 1) setState(() => _barBottom = y);
  }

  Offset? _pinOnScreen() {
    final StationHit? h = _calloutFor;
    if (h == null || _mapSize.isEmpty) return null;
    final LatLng p = LatLng(h.station.lat, h.station.lng);
    return mapScreenOf(p, _cam, _mapCentre) + _pinFix;
  }

  /// Lines our maths up with where the map really drew the pin.
  Future<void> _calibrate([StationHit? of]) async {
    final GoogleMapController? m = _map;
    final StationHit? h = of ?? _calloutFor;
    if (m == null || h == null) return;
    final LatLng p = LatLng(h.station.lat, h.station.lng);
    try {
      final ScreenCoordinate sc = await m.getScreenCoordinate(p);
      if (!mounted) return;
      // Android answers in device pixels, iOS in points.
      final double k = defaultTargetPlatform == TargetPlatform.android
          ? MediaQuery.devicePixelRatioOf(context)
          : 1;
      final Offset fix =
          Offset(sc.x / k, sc.y / k) - mapScreenOf(p, _cam, _mapCentre);
      if (fix.distance < 120 && (fix - _pinFix).distance > 1) {
        _pinFix = fix;
        _camTick.value++;
      }
    } catch (e) {
      debugPrint('[callout] $e');
    }
  }

  bool get _calloutShowing {
    final String? id = _pickedStation?.station.id;
    return id != null &&
        id == _landedId &&
        id == _calloutFor?.station.id &&
        !_detailOpen;
  }

  /// The picked charger's card, its pointer on the pin. Hidden while the
  /// pin is off the open part of the map.
  Widget _callout(BoxConstraints box) {
    final StationHit h = _calloutFor!;
    final Station s = h.station;
    final double w = math.min(box.maxWidth - 32, 360);
    final Offset? pt = _pinOnScreen();
    final bool show =
        _calloutShowing &&
        pt != null &&
        pt.dx > 0 &&
        pt.dx < box.maxWidth &&
        pt.dy > _chromeBottom() + 24 &&
        pt.dy < box.maxHeight * (1 - _extent.value) + 8;
    final Offset p = pt ?? Offset(box.maxWidth / 2, box.maxHeight / 2);
    final ({double left, double pointerX}) at = calloutPlacement(
      pinX: p.dx,
      width: w,
      mapWidth: box.maxWidth,
    );
    final bool isStop = _via.any((v) => v.stationId == s.id);
    return Stack(
      children: [
        // A soft ring on the ground under the picked pin.
        if (show)
          Positioned(
            left: p.dx - 26,
            top: p.dy - 26,
            child: const PbPulse(size: 52),
          ),
        Positioned(
          left: at.left,
          width: w,
          bottom: box.maxHeight - p.dy + kSelectedPinHeight + 2,
          child: CalloutPop(
            key: ValueKey<String>(s.id),
            visible: show,
            pointer: at.pointerX / w * 2 - 1,
            onHidden: () {
              if (mounted && _pickedStation?.station.id != s.id) {
                setState(() => _calloutFor = null);
              }
            },
            child: StationCallout(
              key: _calloutKey,
              station: s,
              distance:
                  _distanceTo(LatLng(s.lat, s.lng)) ??
                  (h.km > 0 ? fmtKm(h.km) : null),
              pointerX: at.pointerX,
              onClose: _clearPick,
              onDirections: () => _directionsTo(s),
              onDetails: _openDetails,
              saved: _saved.containsKey(s.id),
              onSave: () => _saveStation(s),
              onRequest: s.isPowerbunk
                  ? () => openRequestCharge(context, s)
                  : null,
              onAddStop: _dest != null && (isStop || _via.length < _maxStops)
                  ? () => _toggleStop(h)
                  : null,
              isStop: isStop,
            ),
          ),
        ),
      ],
    );
  }

  /// "Tata Power" from a search: only that operator's chargers in the list.
  bool _opOk(Station s) {
    final String? op = _operatorOnly?.toLowerCase();
    return op == null ||
        '${s.name} ${s.operator ?? ''}'.toLowerCase().contains(op);
  }

  Object? _closestKey;
  List<NearItem> _closestCache = const [];

  /// The closest chargers to the map centre, in view or not, so the list
  /// is not empty when the map shows an area without any.
  List<NearItem> _closest(LatLng o) {
    final ChargeFilters f = _f;
    final Object key = Object.hash(o, _index.revision.value, f, _operatorOnly);
    if (key == _closestKey) return _closestCache;
    _closestKey = key;
    return _closestCache = [
      for (final StationHit h
          in _index
              .nearest(o.latitude, o.longitude, limit: 1000000)
              .where((h) => f.matchesStation(h.station) && _opOk(h.station))
              .take(10))
        NearItem(h.km, hit: h),
    ];
  }

  /// The chargers in view; when there are none, the closest ones, with how
  /// far the first one is.
  ({List<NearItem> items, double? closestKm}) _nearItems() {
    final LatLng? o = _origin;
    if (o == null) return (items: const [], closestKm: null);
    final LatLngBounds? b = _bounds;
    final List<NearItem> items = [];
    for (final Charger c in widget.data.chargers) {
      if (!_valid(c)) continue;
      if (b != null &&
          (c.lat < b.southwest.latitude ||
              c.lat > b.northeast.latitude ||
              c.lng < b.southwest.longitude ||
              c.lng > b.northeast.longitude)) {
        continue;
      }
      final double km =
          Geolocator.distanceBetween(o.latitude, o.longitude, c.lat, c.lng) /
          1000;
      if (_f.matchesCharger(c)) items.add(NearItem(km, charger: c));
    }
    final ChargeFilters f = _f;
    items.addAll(
      _stations
          .where((h) => f.matchesStation(h.station) && _opOk(h.station))
          .take(_listLimit)
          .map((h) => NearItem(h.km, hit: h)),
    );
    if (items.isEmpty) {
      final List<NearItem> far = _closest(o);
      return (
        items: sortNear([...far], _filters.sort),
        closestKm: far.isEmpty ? null : far.first.km,
      );
    }
    return (items: sortNear(items, _filters.sort), closestKm: null);
  }

  /// The chargers the Filters screen counts from: the ones around (or
  /// around the destination), before filters.
  List<Station> _filterPool() {
    final LatLng? c = _dest == null ? null : _posOf(_dest!);
    final Iterable<Station> base = c != null
        ? _index
              .nearest(c.latitude, c.longitude, limit: 400)
              .where((h) => h.km <= 10)
              .map((h) => h.station)
        : _stations.map((h) => h.station);
    return base.where(_opOk).toList();
  }

  Future<void> _openFilters() async {
    _searchFocus.unfocus();
    final ChargeFilters? f = await showFiltersSheet(
      context,
      initial: _filters,
      pool: _filterPool(),
      vehicle: _vehicle,
    );
    if (f == null || !mounted || f == _filters) return;
    _setFilters(f);
  }

  void _setFilters(ChargeFilters f) {
    setState(() => _filters = f);
    _autoPick();
    _rebuildClusters();
    _widenHome();
  }

  /// Locate button, like Google Maps:
  /// 1st tap = go to me, 2nd = follow phone direction, 3rd = back to north-up.
  Future<void> _onLocate() async {
    if (_me == null) {
      final LocationResult r = await _locate();
      if (!mounted) return;
      if (r.position == null) {
        _explain(r.issue);
        return;
      }
    }
    final LatLng me = _me!;
    _homeKm = 0;
    switch (_follow) {
      case FollowMode.free:
        setState(() => _follow = FollowMode.centered);
        // If the list was showing another area, bring it back to me.
        if (!_originIsMe) _loadStations(me, isMe: true);
        await _map?.animateCamera(
          CameraUpdate.newCameraPosition(
            CameraPosition(
              target: me,
              zoom: _locateZoom,
              bearing: _northLock ? 0 : _cam.bearing,
            ),
          ),
        );
        break;
      case FollowMode.centered:
        if (_northLock) {
          _snack('North lock is on. Tap the compass to unlock.');
          return;
        }
        if (_heading == null) {
          _snack("This phone's compass isn't available.");
          return;
        }
        setState(() => _follow = FollowMode.heading);
        await _map?.animateCamera(
          CameraUpdate.newCameraPosition(
            CameraPosition(target: me, zoom: _locateZoom, bearing: _heading!),
          ),
        );
        break;
      case FollowMode.heading:
        setState(() => _follow = FollowMode.centered);
        await _map?.animateCamera(
          CameraUpdate.newCameraPosition(
            CameraPosition(target: me, zoom: _locateZoom, bearing: 0),
          ),
        );
        break;
    }
  }

  /// Compass button: lock the map to north, or unlock it.
  Future<void> _toggleNorthLock() async {
    if (_northLock) {
      setState(() => _northLock = false);
      return;
    }
    setState(() {
      _northLock = true;
      if (_follow == FollowMode.heading) _follow = FollowMode.centered;
    });
    await _map?.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: _cam.target, zoom: _cam.zoom),
      ),
    );
  }

  /// I moved the map with my fingers: stop following.
  void _dropFollow() {
    _homeKm = 0;
    if (_follow != FollowMode.free) setState(() => _follow = FollowMode.free);
  }

  void _snack(String text, {String? label, VoidCallback? onTap}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: PbColors.brand,
          // Float above the drawer so the message never covers the list.
          // (M10)
          margin: EdgeInsets.fromLTRB(
            24,
            0,
            24,
            _mapSize.isEmpty || _drawerOpen ? 84 : _closedPx + 12,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          content: Text(
            text,
            style: TextStyle(
              fontFamily: PbText.family,
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: PbColors.onBrand,
            ),
          ),
          action: label == null
              ? null
              : SnackBarAction(
                  label: label,
                  textColor: PbColors.onBrand,
                  onPressed: onTap ?? () {},
                ),
        ),
      );
  }

  void _explain(LocationIssue issue) {
    switch (issue) {
      case LocationIssue.servicesOff:
        _snack(
          'Location is off, so we show chargers around central Chennai.',
          label: 'Turn on',
          onTap: _loc.openLocationSettings,
        );
        break;
      case LocationIssue.denied:
        _snack(
          'Allow location to see chargers near you.',
          label: 'Allow',
          onTap: _onLocate,
        );
        break;
      case LocationIssue.deniedForever:
        _snack(
          'Location is blocked for Powerbunk. Allow it in Settings.',
          label: 'Settings',
          onTap: _loc.openAppSettings,
        );
        break;
      case LocationIssue.unavailable:
        _snack(
          "Couldn't find your location. Showing central Chennai.",
          label: 'Retry',
          onTap: _onLocate,
        );
        break;
      case LocationIssue.none:
        break;
    }
  }

  void _openLayers() {
    // Street View shows what is picked, else the middle of the map.
    final Station? s = _pickedStation?.station;
    final LatLng? dest = _dest?.pos;
    final (String name, LatLng at) = s != null
        ? (s.name, LatLng(s.lat, s.lng))
        : dest != null
        ? (_dest!.label, dest)
        : ('Middle of the map', _cam.target);
    showMapLayersSheet(
      context,
      type: _mapType,
      traffic: _traffic,
      onType: (t) => setState(() => _mapType = t),
      onTraffic: (v) => setState(() => _traffic = v),
      streetViewAt: name,
      onStreetView: () => _openStreetView(
        s == null && dest == null ? 'Street View' : name,
        at,
      ),
    );
  }

  void _onFocus() {
    final String? id = widget.focus.value;
    if (id == null) return;
    for (final c in widget.data.chargers) {
      if (c.id == id) {
        _focusCharger(c);
        return;
      }
    }
  }

  void _focusCharger(Charger c) {
    if (!_valid(c)) return;
    _homeKm = 0;
    setState(() {
      _selectedId = c.id;
      _pickedStation = null;
      _follow = FollowMode.free;
    });
    _closeDrawer();
    final GoogleMapController? m = _map;
    if (m == null) return;
    m.animateCamera(CameraUpdate.newLatLngZoom(LatLng(c.lat, c.lng), 16));
    Future<void>.delayed(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      m.showMarkerInfoWindow(MarkerId(c.id)).catchError((Object _) {});
    });
  }

  String? _distanceTo(LatLng p) {
    final LatLng? me = _me;
    if (me == null) return null;
    final double km =
        Geolocator.distanceBetween(
          me.latitude,
          me.longitude,
          p.latitude,
          p.longitude,
        ) /
        1000;
    return fmtKm(km);
  }

  // ---------- trip: place → From / To, stops, route ----------

  LatLng? _posOf(TripPoint p) => p.isMe ? _me : p.pos;

  /// The drawer has two positions: closed (the map) and full screen.
  void _openDrawer() {
    _sheetToTop();
    _moveDrawer(1);
  }

  void _sheetToTop() {
    final ScrollController? sc = _sheetScroll;
    if (sc != null && sc.hasClients && sc.offset > 0) sc.jumpTo(0);
  }

  void _closeDrawer() {
    if (_mapSize.isEmpty) return;
    // Picking a charger makes the closed drawer lower. The drawer knows that
    // after the next frame; before it, it would stop too high.
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (!mounted) return;
        _moveDrawer(
          ChargeDrawer.closedSize(context, _mapSize.height, _drawerExtra),
        );
      })
      ..ensureVisualUpdate();
  }

  void _moveDrawer(double size) {
    if (!_sheetCtl.isAttached || (_sheetCtl.size - size).abs() < 0.005) return;
    _sheetCtl.animateTo(size, duration: PbMotion.sheet, curve: PbMotion.curve);
  }

  void _onDrawerMoved(double from, double to) {
    final bool open = to > 0.5;
    // Details dragged back down: the card returns to the map.
    final bool dropDetail = _detailOpen && to < from - 0.001 && to < 0.4;
    // Pulled up with a charger picked: these are its details.
    final bool raiseDetail =
        !_detailOpen && _pickedStation != null && to > from && to > 0.4;
    if (open == _drawerOpen && !dropDetail && !raiseDetail) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _drawerOpen = _extent.value > 0.5;
        if (dropDetail) _detailOpen = false;
      });
      if (raiseDetail && _pickedStation != null && _extent.value > 0.4) {
        _showDetails();
      }
    });
  }

  /// A place was chosen: pin it, show chargers in and around it, and turn
  /// the search bar into From (my location) / To (the place).
  Future<void> _openPlace(
    TripPoint dest, {
    LatLngBounds? area,
  }) async {
    _closeSearch();
    _homeKm = 0;
    setState(() {
      _dest = dest;
      _from = const TripPoint.me();
      _via = const [];
      _dropRoutes();
      _pickedStation = null;
      _selectedId = dest.stationId;
      _follow = FollowMode.free;
    });
    _closeDrawer();
    _focusAround(dest.pos!, area);
    _loadGoogleEv(dest.pos!);
    _ocm.area(dest.pos!.latitude, dest.pos!.longitude, 10).then((found) {
      if (found != null && found.isNotEmpty) _index.addArea(found);
    });
    await _drive();
  }

  /// Camera on the place and the chargers around it (5 km, else 10 km).
  void _focusAround(LatLng c, [LatLngBounds? area]) {
    final List<NearItem> near = _nearOf(c);
    final List<LatLng> pts = [
      c,
      for (final NearItem it in near.take(8))
        LatLng(it.hit!.station.lat, it.hit!.station.lng),
      if (area != null) ...[area.southwest, area.northeast],
    ];
    if (pts.length < 2) {
      _map?.animateCamera(CameraUpdate.newLatLngZoom(c, 14));
      return;
    }
    _fitPoints(pts);
  }

  /// Chargers within 5 km of [c] (10 km if none, else the closest few),
  /// nearest first, with the filters, vehicle and operator applied.
  List<NearItem> _nearOf(LatLng c) {
    final ChargeFilters f = _f;
    final List<NearItem> all = [
      for (final StationHit h in _index.nearest(
        c.latitude,
        c.longitude,
        limit: 1000000,
      ))
        if (f.matchesStation(h.station) && _opOk(h.station))
          NearItem(h.km, hit: h),
    ];
    List<NearItem> within(double km) =>
        all.takeWhile((it) => it.km <= km).toList();
    List<NearItem> near = within(5);
    if (near.isEmpty) near = within(10);
    if (near.isEmpty) near = all.take(5).toList();
    final List<NearItem> out = sortNear(near, f.sort);
    return out.length > 60 ? out.sublist(0, 60) : out;
  }

  List<NearItem> _nearDest() {
    final LatLng? c = _dest == null ? null : _posOf(_dest!);
    if (c == null) return const [];
    final ChargeFilters f = _f;
    final Object key = Object.hash(c, _index.revision.value, f, _operatorOnly);
    if (key == _nearKey) return _nearCache;
    _nearKey = key;
    return _nearCache = _nearOf(c);
  }

  /// Travel time and arrival for the drawer.
  TripEta get _eta {
    final RouteResult? r = _route;
    if (r != null) {
      return _choosing
          ? TripEta.arrival(r, DateTime.now())
          : TripEta.of(r, DateTime.now());
    }
    if (_routeLoading) return TripEta.waiting;
    if (_routeFailed) return TripEta.failed;
    return _me == null ? TripEta.noLocation : TripEta.waiting;
  }

  /// The start or the destination changed: forget the routes.
  void _dropRoutes() {
    _route = null;
    _options = const [];
    _picked = 0;
    _pickedByHand = false;
    _routeFailed = false;
  }

  /// A route card or a grey line was tapped.
  void _pickRoute(int i) {
    if (!_choosing || i < 0 || i >= _options.length) return;
    _pickedByHand = true;
    _showOption(i);
  }

  void _showOption(int i) {
    _drawTimer?.cancel();
    setState(() {
      _drawn = 1;
      _picked = i;
      _route = _options[i];
    });
  }

  /// The chargers or filters changed: if the route we chose has none left
  /// but another one has, show that one. The driver's own pick stays.
  void _autoPick() {
    if (!_choosing || _pickedByHand) return;
    if (_wayOn(_options[_picked]).isNotEmpty) return;
    final int i = firstRoute([
      for (final RouteResult r in _options) _wayOn(r).length,
    ]);
    if (i != _picked) _showOption(i);
  }

  /// A point that keeps a trip with [stops] on the picked road, and the
  /// stop it comes before. Null when there was nothing to pick.
  ({LatLng pos, int at})? _keepRoad(List<LatLng> stops) {
    if (_options.length < 2) return null;
    final RouteResult road = _options[_picked];
    final ({LatLng pos, double km})? p = pointOnlyOn(road.points, [
      for (final RouteResult r in _options)
        if (!identical(r, road)) r.points,
    ]);
    if (p == null) return null;
    final int? at = passBefore(road.points, p.km, stops);
    return at == null ? null : (pos: p.pos, at: at);
  }

  /// Finds the routes, or the one route through the stops, and shows it.
  Future<void> _drive() async {
    final TripPoint? d = _dest;
    if (d == null) return;
    final int mine = ++_routeSeq;
    if (_via.isEmpty &&
        _options.isNotEmpty &&
        DateTime.now().difference(_optionsAt).inMinutes < 10) {
      // The last stop was removed: the same routes again.
      _routeLoading = false;
      _routeFailed = false;
      _showOption(_picked);
      _fitPoints([for (final RouteResult r in _options) ...r.points]);
      return;
    }
    final List<TripPoint> points = [_from, ..._via, d];
    if (_me == null && points.any((p) => p.isMe)) {
      final LocationResult r = await _locate();
      if (!mounted || mine != _routeSeq) return;
      if (r.position == null) {
        setState(() => _routeLoading = false);
        return;
      }
    }
    final List<LatLng> at = [for (final TripPoint p in points) _posOf(p)!];
    setState(() {
      _routeLoading = true;
      _routeFailed = false;
    });
    try {
      final List<LatLng> stops = at.sublist(1, at.length - 1);
      final ({LatLng pos, int at})? keep = stops.isEmpty
          ? null
          : _keepRoad(stops);
      final List<RouteResult> found = await _routes.drive(
        at.first,
        at.last,
        via: stops,
        pass: keep?.pos,
        passAt: keep?.at ?? 0,
      );
      if (!mounted || mine != _routeSeq) return;
      setState(() {
        if (stops.isEmpty) {
          _options = found;
          _optionsAt = DateTime.now();
          _pickedByHand = false;
          _picked = firstRoute([
            for (final RouteResult r in found) _wayOn(r).length,
          ]);
          _route = found[_picked];
        } else {
          _route = found.first;
        }
        _routeLoading = false;
        _drawRoute();
      });
      // The drawer may have grown by the route cards: fit after that.
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || mine != _routeSeq) return;
      _fitPoints([for (final RouteResult r in found) ...r.points]);
    } catch (e) {
      debugPrint('[route] failed: $e');
      if (!mounted || mine != _routeSeq) return;
      setState(() {
        _route = null;
        _routeLoading = false;
        _routeFailed = true;
      });
    }
  }

  /// Adds or removes a charger as a stop, then redraws the route.
  void _toggleStop(StationHit h) {
    final bool has = _via.any((x) => x.stationId == h.station.id);
    if (!has && _via.length >= _maxStops) {
      _snack('Up to $_maxStops stops. Remove one first.');
      return;
    }
    // A new stop goes where it comes on the drive.
    final Map<String, double> along = {
      if (_route case final RouteResult r)
        for (final NearItem it in _wayOn(r)) it.hit!.station.id: it.km,
    };

    final List<TripPoint> next = has
        ? _via.where((x) => x.stationId != h.station.id).toList()
        : insertStop(
            _via,
            TripPoint(
              h.station.name,
              LatLng(h.station.lat, h.station.lng),
              stationId: h.station.id,
            ),
            (p) => along[p.stationId] ?? double.infinity,
          );
    setState(() => _via = next);
    _drive();
  }

  /// Chargers on the way of [r] (within 2 km), in driving order, without
  /// the ones at the destination. km = how far along the route they are.
  /// Cached until the data, the filters or the destination change.
  List<NearItem> _wayOn(RouteResult r) {
    final ChargeFilters f = _f;
    final String? destId = _dest?.stationId;
    final Object key = (_index.revision.value, f, _operatorOnly, destId);
    if (key != _alongKey) {
      _alongKey = key;
      _alongCache = Map.identity();
    }
    return _alongCache[r] ??= () {
      final double end = destinationKm(r.meters / 1000);
      final LatLng to = r.points.last;
      return [
        for (final NearItem it in chargersAlong(
          r.points,
          _index.all.where((s) => f.matchesStation(s) && _opOk(s)),
        ))
          if (it.hit!.station.id != destId &&
              Geolocator.distanceBetween(
                    it.hit!.station.lat,
                    it.hit!.station.lng,
                    to.latitude,
                    to.longitude,
                  ) >
                  end * 1000)
            it,
      ];
    }();
  }

  /// The trip's chargers: on the way (driving order, unless the driver
  /// asked for another), then at the destination. None is in both.
  ({List<NearItem> way, List<NearItem> dest}) _tripItems() {
    final RouteResult? r = _route;
    final ChargeSort sort = _f.sort;
    List<NearItem> way = r == null ? const [] : _wayOn(r);
    final Set<String> ids = {for (final it in way) it.hit!.station.id};
    if (sort != ChargeSort.relevance && sort != ChargeSort.nearest) {
      way = sortNear([...way], sort);
    }
    return (
      way: way,
      dest: [
        for (final NearItem it in _nearDest())
          if (!ids.contains(it.hit!.station.id) &&
              it.hit!.station.id != _dest?.stationId)
            it,
      ],
    );
  }

  /// Drive time to a stop, for the trip panel: "18 min".
  String? _stopTime(int i) {
    final RouteResult? r = _route;
    if (r == null || r.legSeconds.length <= i || _routeLoading) return null;
    int sum = 0;
    for (int k = 0; k <= i; k++) {
      sum += r.legSeconds[k];
    }
    return fmtDuration(sum);
  }

  /// Leaves the trip: back to the home map.
  void _exitTrip() {
    _endTrip();
    _closeDrawer();
    _goHome();
  }

  void _endTrip() {
    _routeSeq++;
    setState(() {
      _dest = null;
      _pickedStation = null;
      _selectedId = null;
      _detailOpen = false;
      _from = const TripPoint.me();
      _via = const [];
      _dropRoutes();
      _routeLoading = false;
      _editing = _Edit.none;
      _operatorOnly = null;
    });
    _refreshVisible();
  }

  void _swap() {
    final TripPoint? d = _dest;
    if (d == null) return;
    setState(() {
      _dest = _from;
      _from = d;
      _dropRoutes();
    });
    _drive();
  }

  /// A row of the trip panel was dragged to another place.
  void _movePoint(int from, int to) {
    final TripPoint? d = _dest;
    if (d == null || from == to) return;
    final List<TripPoint> p = moveTripPoint([_from, ..._via, d], from, to);
    setState(() {
      if (identical(_from, p.first) && identical(d, p.last)) {
        _route = null; // only the stops moved
      } else {
        _dropRoutes();
      }
      _from = p.first;
      _via = p.sublist(1, p.length - 1);
      _dest = p.last;
    });
    _drive();
  }

  /// Directions to a charger: a trip to it.
  void _directionsTo(Station s) {
    _engage.log(s, 'directions');
    _openPlace(TripPoint(s.name, LatLng(s.lat, s.lng), stationId: s.id));
  }

  // Changing a From / To / stop field: the search bar comes back for it.
  void _startEdit(_Edit e, [int i = 0]) {
    final String text = switch (e) {
      _Edit.from => _from.isMe ? '' : _from.label,
      _Edit.to => (_dest?.isMe ?? true) ? '' : _dest!.label,
      _Edit.stop => _via[i].isMe ? '' : _via[i].label,
      _ => '',
    };
    setState(() {
      _editing = e;
      _editIndex = i;
      _search.text = text;
      _search.selection = TextSelection(
        baseOffset: 0,
        extentOffset: text.length,
      );
      _matches = const [];
    });
    _searchFocus.requestFocus();
  }

  void _cancelEdit() {
    _debounce?.cancel();
    _search.clear();
    _searchFocus.unfocus();
    setState(() {
      _editing = _Edit.none;
      _matches = const [];
      _searching = false;
    });
  }

  void _applyEdit(TripPoint p) {
    final _Edit e = _editing;
    _cancelEdit();
    setState(() {
      switch (e) {
        case _Edit.from:
          _from = p;
          _dropRoutes();
        case _Edit.to:
          _dest = p;
          _dropRoutes();
          _nearKey = null;
        case _Edit.stop:
          _via = [..._via]..[_editIndex] = p;
        case _Edit.newStop:
          _via = [..._via, p];
        case _Edit.none:
          break;
      }
      _route = null;
    });
    if (e == _Edit.to && p.pos != null) _focusAround(p.pos!);
    _drive();
  }

  /// Opens the Google Maps app with turn-by-turn directions and the stops.
  Future<void> _startNavigation() async {
    final TripPoint? d = _dest;
    if (d == null) return;
    final LatLng? to = _posOf(d);
    if (to == null) return;
    String ll(LatLng p) => '${p.latitude},${p.longitude}';
    final String origin = _from.isMe ? '' : '&origin=${ll(_from.pos!)}';
    final List<LatLng> via = [
      for (final TripPoint v in _via)
        if (_posOf(v) case final LatLng p) p,
    ];
    // Google Maps picks its own road. For another one, send a point on it.
    // (A phone's browser takes 3 points at most.)
    if (_options.length > 1 && !_options[_picked].isDefault && via.length < 3) {
      final ({LatLng pos, int at})? keep = _keepRoad(via);
      if (keep != null) via.insert(keep.at, keep.pos);
    }
    final String wp = via.isEmpty
        ? ''
        : '&waypoints=${Uri.encodeComponent(via.map(ll).join('|'))}';
    final Uri uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1'
      '$origin&destination=${ll(to)}$wp&travelmode=driving',
    );
    bool ok = false;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok) _snack("Couldn't open Google Maps.");
  }

  /// Long-press on the map: drop a pin there and plan to it.
  Future<void> _dropPin(LatLng p) async {
    String label = 'Dropped pin';
    try {
      final PlaceAddress a = await _places.reverseGeocode(p);
      if (a.title.isNotEmpty) label = a.title;
    } catch (_) {}
    if (!mounted) return;
    if (_editing != _Edit.none) {
      _applyEdit(TripPoint(label, p));
    } else {
      _openPlace(TripPoint(label, p));
    }
  }

  /// Street photos around [p], full screen inside the app.
  void _openStreetView(String title, LatLng p) {
    _searchFocus.unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StreetViewScreen(title: title, position: p),
      ),
    );
  }

  // ---------- save, share, report ----------

  Future<void> _saveStation(Station s) async {
    final SavedCharger? cur = _saved[s.id];
    final SaveChoice? c = await showSaveTagSheet(
      context,
      stationName: s.name,
      saved: cur != null,
      tag: cur?.tag,
      label: cur?.label ?? '',
    );
    if (c == null || !mounted) return;
    try {
      if (c.remove) {
        await _savedRepo.remove(s.id);
        _snack('Removed from saved.');
      } else if (cur == null) {
        await _savedRepo.save(s, tag: c.tag, label: c.label);
        _engage.log(s, 'save');
        _snack('Saved.');
      } else {
        await _savedRepo.setTag(s.id, tag: c.tag, label: c.label);
        _snack('Updated.');
      }
    } catch (e) {
      debugPrint('[saved] write failed: $e');
      _snack("Couldn't save. Please try again.");
    }
  }

  Future<void> _shareStation(Station s) async {
    final String link =
        'https://www.google.com/maps/search/?api=1&query=${s.lat},${s.lng}';
    final String text =
        '${s.name}\n'
        '${s.displayAddress.isEmpty ? '' : '${s.displayAddress}\n'}'
        '$link\nFound on Powerbunk';
    try {
      await SharePlus.instance.share(ShareParams(text: text, subject: s.name));
    } catch (e) {
      debugPrint('[share] failed: $e');
      _snack("Couldn't open sharing.");
    }
  }

  Future<void> _reportStation(Station s) async {
    final ReportChoice? c = await showReportSheet(context, stationName: s.name);
    if (c == null || !mounted) return;
    try {
      await _reportRepo.submit(station: s, reason: c.reason, note: c.note);
      _snack('Thanks. We will look into it.');
    } on AlreadyReportedException {
      _snack('You already reported this charger. Thank you.');
    } catch (e) {
      debugPrint('[report] failed: $e');
      _snack("Couldn't send the report. Please try again.");
    }
  }

  /// Opens a saved station: looks it up in the station list, then shows its
  /// card. If it is no longer in the list, offers to remove it.
  Future<void> _openSaved(SavedCharger s) async {
    final Station? st = _index.byId(s.stationId);
    if (st == null) {
      _snack(
        'That charger is no longer listed.',
        label: 'Remove',
        onTap: () => _savedRepo.remove(s.stationId),
      );
      return;
    }
    final double km =
        Geolocator.distanceBetween(
          _cam.target.latitude,
          _cam.target.longitude,
          st.lat,
          st.lng,
        ) /
        1000;
    _pickStation(StationHit(st, km));
  }

  List<Widget> _savedRows() {
    final List<SavedCharger> list = _saved.values.toList()
      ..sort(
        (a, b) => (b.savedAt ?? DateTime.now()).compareTo(
          a.savedAt ?? DateTime.now(),
        ),
      );
    if (list.isEmpty) {
      return [
        const SizedBox(height: 16),
        Text(
          'Nothing saved yet',
          textAlign: TextAlign.center,
          style: PbText.cardTitle,
        ),
        const SizedBox(height: 6),
        Text(
          'Tap a station on the map, then tap Save to keep it here.',
          textAlign: TextAlign.center,
          style: PbText.body,
        ),
        const SizedBox(height: 20),
      ];
    }
    final List<Widget> rows = [];
    for (final SavedCharger s in list) {
      rows.add(
        SavedRow(
          saved: s,
          distance: _distanceTo(LatLng(s.lat, s.lng)),
          onTap: () => _openSaved(s),
        ),
      );
      rows.add(const SizedBox(height: 9));
    }
    return rows;
  }

  // ---------- search ----------

  /// Typing: understand the query; ask Google only about the place words
  /// ("show chargers near Ady" → "Ady").
  void _onQuery(String v) {
    _debounce?.cancel();
    final SearchIntent it = parseSearch(v);
    final String q = _editing != _Edit.none
        ? v.trim()
        : (it.place.isNotEmpty ? it.place : (it.aboutChargers ? '' : v.trim()));
    if (q.length < 3) {
      _seq++;
      setState(() {
        _matches = const [];
        _searching = false;
      });
      return;
    }
    setState(() => _searching = true);
    _debounce = Timer(const Duration(milliseconds: 300), () => _run(q));
  }

  Future<void> _run(String q) async {
    final int mine = ++_seq;
    try {
      final List<PlaceSuggestion> r = await _places.autocomplete(
        q,
        session: _session ??= _places.newSession(),
        near: _me ?? _cam.target,
      );
      if (!mounted || mine != _seq) return;
      setState(() {
        _matches = r;
        _searching = false;
      });
    } catch (_) {
      if (!mounted || mine != _seq) return;
      setState(() {
        _matches = const [];
        _searching = false;
      });
    }
  }

  /// My own chargers that match every word of the query (instant, no network).
  List<SearchHit> _ownHits(String q) {
    if (q.isEmpty) return const [];
    final List<String> words = _wordsOf(q);
    if (words.isEmpty) return const [];
    final List<SearchHit> out = [];
    for (final Charger c in widget.data.chargers) {
      if (!_valid(c)) continue;
      final String name = c.displayName(widget.data.firstName);
      final List<String> nameWords = _wordsOf(name);
      final List<String> addrWords = _wordsOf(
        '${c.addressTitle} ${c.addressSubtitle} ${c.locality}',
      );
      if (words.every((w) => _matchWord(w, nameWords, addrWords))) {
        out.add(
          SearchHit(
            title: name,
            subtitle:
                'Yours · ${c.addressTitle.isNotEmpty ? c.addressTitle : c.locality}',
            charger: c,
          ),
        );
      }
      if (out.length == 3) break;
    }
    return out;
  }

  static const Set<String> _searchNoise = {
    'charger',
    'chargers',
    'charging',
    'charge',
    'station',
    'stations',
    'ev',
    'near',
    'nearby',
    'show',
    'me',
    'find',
    'in',
    'at',
    'the',
    'a',
    'around',
    'point',
    'points',
    'for',
    'to',
    'on',
    'way',
    'route',
  };

  /// Lower-case words of [text] ("Tata Power, Velachery" → tata, power,
  /// velachery).
  static List<String> _wordsOf(String text) => [
    for (final String w in text.toLowerCase().split(RegExp(r'[^a-z0-9]+')))
      if (w.isNotEmpty) w,
  ];

  /// A typed word matches when a word of the name STARTS with it, or, from
  /// 3 letters, when a word of the address does. "ad" no longer matches
  /// every address in Tamil Nadu. (S1)
  static bool _matchWord(String w, List<String> name, List<String> addr) {
    for (final String n in name) {
      if (n.startsWith(w)) return true;
    }
    if (w.length < 3) return false;
    for (final String a in addr) {
      if (a.startsWith(w)) return true;
    }
    return false;
  }

  /// Station words, split once per station and kept, so typing doesn't
  /// re-split thousands of addresses on every key press.
  static final Expando<(List<String>, List<String>)> _stationWords =
      Expando<(List<String>, List<String>)>();

  (List<String>, List<String>) _wordsOfStation(Station s) =>
      _stationWords[s] ??= (
        _wordsOf('${s.name} ${s.operator ?? ''}'),
        _wordsOf(s.address),
      );

  /// Search hits further than this rank below places. (S2)
  static const double _nearHitKm = 25;

  /// Public and Powerbunk chargers whose name or operator has a word
  /// starting with each word typed (address words from 3 letters):
  /// "adyar", "tata power velachery". Instant. Nearby hits first, far ones
  /// separately so they can go below places. (S1, S2)
  ({List<SearchHit> near, List<SearchHit> far}) _stationHits(String raw) {
    final List<String> words = [
      for (final String w in raw.toLowerCase().split(RegExp(r'[^a-z0-9]+')))
        if (w.length > 1 && !_searchNoise.contains(w)) w,
    ];
    if (words.isEmpty) return (near: const [], far: const []);
    final LatLng c = _me ?? _cam.target;
    final List<StationHit> found = [];
    for (final Station s in _index.all) {
      final (List<String> nameW, List<String> addrW) = _wordsOfStation(s);
      if (words.every((w) => _matchWord(w, nameW, addrW))) {
        found.add(
          StationHit(
            s,
            Geolocator.distanceBetween(c.latitude, c.longitude, s.lat, s.lng) /
                1000,
          ),
        );
      }
    }
    found.sort((a, b) => a.km.compareTo(b.km));
    SearchHit hit(StationHit h) => SearchHit(
      title: h.station.name,
      subtitle: [
        if (h.station.liveStatus != null) h.station.liveStatus!,
        if (h.station.powerLabel != null) h.station.powerLabel!,
        if (h.station.connectors.isNotEmpty) h.station.connectorsLabel,
        if (h.station.operator != null) h.station.operator!,
      ].join(' · '),
      station: h.station,
      distance: fmtKm(h.km),
    );
    final Iterable<StationHit> top = found.take(4);
    return (
      near: [
        for (final h in top)
          if (h.km <= _nearHitKm) hit(h),
      ],
      far: [
        for (final h in top)
          if (h.km > _nearHitKm) hit(h),
      ],
    );
  }

  void _remember(String text) {
    _history.add(text).then((r) {
      if (mounted) setState(() => _recents = r);
    });
  }

  void _closeSearch() {
    _debounce?.cancel();
    _seq++;
    _search.clear();
    _searchFocus.unfocus();
    setState(() {
      _matches = const [];
      _searching = false;
      _follow = FollowMode.free;
    });
  }

  /// A row of the search list was tapped.
  Future<void> _pickHit(SearchHit h) async {
    final Station? st = h.station;
    final Charger? c = h.charger;
    if (_editing != _Edit.none) {
      if (st != null) {
        _applyEdit(
          TripPoint(st.name, LatLng(st.lat, st.lng), stationId: st.id),
        );
      } else if (c != null) {
        _applyEdit(TripPoint(h.title, LatLng(c.lat, c.lng)));
      } else {
        final PlaceResult? p = await _placeOf(h.place!);
        if (p != null && mounted) _applyEdit(TripPoint(p.name, p.pos));
      }
      return;
    }
    if (st != null) {
      _remember(st.name);
      _closeSearch();
      final LatLng me = _me ?? _cam.target;
      _pickStation(
        StationHit(
          st,
          Geolocator.distanceBetween(
                me.latitude,
                me.longitude,
                st.lat,
                st.lng,
              ) /
              1000,
        ),
      );
      return;
    }
    if (c != null) {
      _remember(h.title);
      _closeSearch();
      _focusCharger(c);
      return;
    }
    _remember(h.place!.primary);
    final PlaceResult? p = await _placeOf(h.place!);
    if (p == null || !mounted) return;
    _openPlace(
      TripPoint(p.name.isEmpty ? h.title : p.name, p.pos),
      area: p.isArea ? p.viewport : null,
    );
  }

  Future<PlaceResult?> _placeOf(PlaceSuggestion s) async {
    final String session = _session ?? _places.newSession();
    _session = null;
    try {
      return await _places.place(s.placeId, session);
    } catch (_) {
      _snack("Couldn't load that place.");
      return null;
    }
  }

  /// Enter / the "understood" row: do what the query asks.
  ///   "chargers near Adyar"  → trip mode at Adyar, chargers around it
  ///   "fast CCS2 near me"    → filters on, nearby list
  ///   "Guindy to OMR"        → route with chargers on the way
  /// With [keepTrip] a trip stays open when only filters were asked for.
  Future<void> _smartSearch(String text, {bool keepTrip = false}) async {
    final String raw = text.trim();
    if (raw.isEmpty) return;
    final SearchIntent it = parseSearch(raw);
    final LatLng near = _me ?? _cam.target;

    if (_editing != _Edit.none) {
      setState(() => _searching = true);
      final PlaceResult? p = await _places.resolve(raw, near: near);
      if (!mounted) return;
      setState(() => _searching = false);
      if (p == null) {
        _snack("Couldn't find “$raw”. Try another name.");
        return;
      }
      _applyEdit(TripPoint(p.name, p.pos));
      return;
    }

    _remember(raw);
    _applyIntent(it);

    // By voice during a trip, "only fast chargers" filters the trip.
    if (keepTrip && _dest != null && it.place.isEmpty && it.hasFilters) {
      _search.clear();
      _autoPick();
      _openDrawer();
      return;
    }
    setState(() => _searching = true);

    if (it.place.isEmpty) {
      // "fast chargers near me", "tata power": the nearby list, filtered.
      _closeSearch();
      _endTrip();
      _goHome();
      _rebuildClusters();
      _openDrawer();
      return;
    }

    final PlaceResult? to = await _places.resolve(it.place, near: near);
    PlaceResult? from;
    if (it.route && it.routeFrom.isNotEmpty) {
      from = await _places.resolve(it.routeFrom, near: near);
    }
    if (!mounted) return;
    setState(() => _searching = false);
    if (to == null) {
      _snack("Couldn't find “${it.place}”. Try another name.");
      return;
    }
    await _openPlace(
      TripPoint(to.name.isEmpty ? it.place : to.name, to.pos),
      area: to.isArea ? to.viewport : null,
    );
    if (from != null && mounted) {
      setState(() {
        _from = TripPoint(from!.name, from.pos);
        _dropRoutes();
      });
      _drive();
    }
  }

  void _applyIntent(SearchIntent it) {
    // Filters the driver typed become chips they can remove.
    ChargeFilters f = _filters;
    if (it.fast) f = f.withType('DC');
    if (it.minKw != null) f = f.withKw(it.minKw);
    if (it.plugs.isNotEmpty) f = f.withPlugs(it.plugs);
    if (it.freeNow) f = f.copyWith(freeNow: true);
    if (it.openNow) f = f.copyWith(openNow: true);
    if (it.minRating != null) f = f.copyWith(minRating: it.minRating);
    if (it.places.isNotEmpty) {
      f = f.copyWith(places: {...f.places, ...it.places});
    }
    if (it.vehicles.isNotEmpty) {
      f = f.copyWith(vehicles: {...f.vehicles, ...it.vehicles});
    }
    final ChargeSort? sort = switch (it.sort) {
      'cheapest' => ChargeSort.cheapest,
      'rating' => ChargeSort.rating,
      'fastest' => ChargeSort.fastest,
      'nearest' => ChargeSort.nearest,
      _ => null,
    };
    if (sort != null) f = f.copyWith(sort: sort);
    setState(() {
      _filters = f;
      _operatorOnly = it.operator ?? _operatorOnly;
    });
  }

  void _useRecent(String text) {
    _search.text = text;
    _search.selection = TextSelection.collapsed(offset: text.length);
    _smartSearch(text);
  }

  // ---------- voice ----------

  Future<void> _toggleVoice() async {
    if (_listening) {
      // Stopped before a word was said: nothing to wait for.
      if (_search.text.trim().isEmpty) {
        _awaitingWords = false;
        await _speech.cancel();
      } else {
        await _speech.stop();
      }
      if (mounted) setState(() => _listening = false);
      return;
    }
    if (!_speechReady) {
      _speechReady = await _speech.initialize(
        onStatus: _onSpeechStatus,
        onError: (_) => _heardNothing(),
      );
      if (!_speechReady) {
        _snack(
          "Voice search isn't available. Allow the microphone in Settings.",
          label: 'Settings',
          onTap: _loc.openAppSettings,
        );
        return;
      }
      try {
        final locales = await _speech.locales();
        final bool hasIndia = locales.any(
          (l) => l.localeId.replaceAll('-', '_') == 'en_IN',
        );
        _localeId = hasIndia ? 'en_IN' : null; // null = phone's default
      } catch (_) {}
    }
    if (!mounted) return;
    // The plugin keeps the listeners of the first map screen: after listing a
    // charger this is a new one.
    _speech
      ..statusListener = _onSpeechStatus
      ..errorListener = (_) => _heardNothing();
    _searchFocus.unfocus();
    if (_drawerOpen) _closeDrawer();
    _search.clear();
    _onQuery('');
    _awaitingWords = true;
    setState(() => _listening = true);
    await _speech.listen(
      onResult: _onSpeech,
      listenOptions: SpeechListenOptions(
        localeId: _localeId,
        listenFor: const Duration(seconds: 20),
        pauseFor: const Duration(seconds: 3),
      ),
    );
  }

  void _onSpeechStatus(String status) {
    if ((status == 'done' || status == 'notListening') && mounted) {
      setState(() => _listening = false);
    }
  }

  bool _awaitingWords = false; // the mic was on and nothing has run yet

  /// The phone gave up: silence, or it could not make out the last words.
  void _heardNothing() {
    if (!mounted || !_awaitingWords) return;
    final String words = _search.text.trim();
    if (words.isNotEmpty) {
      _say(words);
      return;
    }
    _awaitingWords = false;
    setState(() => _listening = false);
    _snack(
      "I didn't catch that.",
      label: 'Examples',
      onTap: () => _runVoice(const VoiceCommand(VoiceAction.help)),
    );
  }

  void _onSpeech(SpeechRecognitionResult r) {
    if (!mounted || !_awaitingWords) return;
    final String words = r.recognizedWords;
    setState(() {
      _search.text = words;
      _search.selection = TextSelection.collapsed(offset: words.length);
    });
    if (r.finalResult && words.trim().isNotEmpty) _say(words);
  }

  /// Runs [words] as if they had just been spoken.
  void _say(String words) {
    _awaitingWords = false;
    if (_listening) {
      _speech.cancel();
      setState(() => _listening = false);
    }
    _runVoice(parseVoice(words));
  }

  /// "Voice search" on the app's icon: listen as soon as the app is open.
  Future<void> _listenIfAsked(Future<void> located) async {
    if (!await VoiceLink.take() || !mounted) return;
    _voicePending = true;
    // The app may start on the Host side.
    widget.onVoice?.call(VoiceAction.map);
    // One question at a time: location first, then the microphone.
    if (await Geolocator.checkPermission() == LocationPermission.denied) {
      await located;
    }
    _voicePending = false;
    if (mounted && !_listening) await _toggleVoice();
  }

  bool _voicePending = false; // holds the first-time tips back

  Future<void> _runVoice(VoiceCommand c) async {
    if (c.action == VoiceAction.search) {
      final String q = c.text;
      if (q.isEmpty) {
        _search.clear();
        setState(() {});
        return;
      }
      await _smartSearch(
        q[0].toUpperCase() + q.substring(1),
        keepTrip: true,
      );
      // A trip hides the search bar: leave no old words in it.
      if (mounted && _dest != null) _search.clear();
      return;
    }
    _closeSearch();
    switch (c.action) {
      case VoiceAction.search:
        break;
      case VoiceAction.nearest:
        await _toNearest(parseSearch(c.text));
      case VoiceAction.planTrip:
        if (_dest != null) {
          _startEdit(_Edit.to);
        } else {
          _searchFocus.requestFocus();
          _snack('Where to? Say or type a place.');
        }
      case VoiceAction.addStop:
        await _addStopByName(c.text);
      case VoiceAction.swapTrip:
        if (_needTrip()) _swap();
      case VoiceAction.startNavigation:
        if (_needTrip()) await _startNavigation();
      case VoiceAction.endTrip:
        if (_needTrip()) _exitTrip();
      case VoiceAction.list:
        // The list itself, not the details of a picked charger.
        setState(() {
          _showSaved = false;
          _pickedStation = null;
          _selectedId = null;
          _detailOpen = false;
        });
        _openDrawer();

      case VoiceAction.directions:
        if (_needPick() case final Station s) _directionsTo(s);
      case VoiceAction.details:
        if (_needPick() != null) _openDetails();
      case VoiceAction.save:
        if (_needPick() case final Station s) await _saveStation(s);
      case VoiceAction.share:
        if (_needPick() case final Station s) await _shareStation(s);
      case VoiceAction.report:
        if (_needPick() case final Station s) await _reportStation(s);
      case VoiceAction.streetView:
        if (_needPick() case final Station s) {
          _openStreetView(s.name, LatLng(s.lat, s.lng));
        }
      case VoiceAction.request:
        // Opens the form. Sending it stays a tap.
        if (_needPick() case final Station s) {
          if (s.isPowerbunk) {
            await openRequestCharge(context, s);
          } else {
            _snack('Only Powerbunk hosts take requests. Try Directions.');
          }
        }

      case VoiceAction.locate:
        setState(() => _follow = FollowMode.free); // = the first tap
        await _onLocate();
      case VoiceAction.trafficOn:
        setState(() => _traffic = true);
      case VoiceAction.trafficOff:
        setState(() => _traffic = false);
      case VoiceAction.satelliteOn:
        setState(() => _mapType = MapType.satellite);
      case VoiceAction.satelliteOff:
        setState(() => _mapType = MapType.normal);
      case VoiceAction.filters:
        await _openFilters();
      case VoiceAction.clearFilters:
        setState(() => _operatorOnly = null);
        _setFilters(const ChargeFilters());
      case VoiceAction.map:
        if (_detailOpen) setState(() => _detailOpen = false);
        _closeDrawer();

      case VoiceAction.saved:
        // The trip's list has no Saved side.
        if (_dest != null) _endTrip();
        setState(() {
          _showSaved = true;
          _pickedStation = null;
          _selectedId = null;
          _detailOpen = false;
        });
        _openDrawer();
      case VoiceAction.vehicles:
        await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const VehiclesScreen()),
        );
      case VoiceAction.addVehicle:
        await openAddVehicle(context);
      case VoiceAction.myRequests:
        await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const MyRequestsScreen()),
        );
      case VoiceAction.notifications:
        widget.onBell();
      case VoiceAction.profile:
        widget.onProfile();
      case VoiceAction.addCharger:
        widget.onAdd();
      case VoiceAction.tutorial:
        if (_dest != null) _exitTrip();
        _replayTour();
      case VoiceAction.help:
        final String? e = await showVoiceHelp(context);
        if (e != null && mounted) _say(e);
      case VoiceAction.impact ||
          VoiceAction.host ||
          VoiceAction.startAccepting ||
          VoiceAction.stopAccepting ||
          VoiceAction.support ||
          VoiceAction.darkMode ||
          VoiceAction.lightMode:
        widget.onVoice?.call(c.action);
    }
  }

  bool _needTrip() {
    if (_dest != null) return true;
    _snack('Start a trip first. Say “chargers on my way to” and a place.');
    return false;
  }

  Station? _needPick() {
    final Station? s = _pickedStation?.station;
    if (s == null) _snack('Tap a charger on the map first, then say it again.');
    return s;
  }

  /// "Take me to the nearest fast charger": directions to the closest one
  /// that fits, is not known to be closed or full, and takes drivers.
  Future<void> _toNearest(SearchIntent it) async {
    _applyIntent(it);
    _rebuildClusters();
    if (_me == null) {
      final LocationResult r = await _locate();
      if (!mounted) return;
      if (r.position == null) {
        _explain(r.issue);
        return;
      }
    }
    await _index.init();
    if (!mounted) return;
    final LatLng me = _me!;
    final List<Station> fits = [
      for (final StationHit h in _index.nearest(
        me.latitude,
        me.longitude,
        limit: 1000000,
      ))
        if (_f.matchesStation(h.station) && _opOk(h.station)) h.station,
    ];
    final Station? best =
        fits
            .where(
              (s) =>
                  s.openNow != false &&
                  s.freeNow != 0 &&
                  (!s.isPowerbunk || s.accepting),
            )
            .firstOrNull ??
        fits.firstOrNull;
    if (best == null) {
      _snack('No charger fits that. Try “clear filters”.');
      return;
    }
    _directionsTo(best);
  }

  /// "Add a stop at Vellore", "add this charger as a stop".
  Future<void> _addStopByName(String name) async {
    if (!_needTrip()) return;
    if (name == VoiceCommand.thisCharger) {
      final StationHit? h = _pickedStation;
      if (_needPick() == null) return;
      if (_via.any((v) => v.stationId == h!.station.id)) {
        _snack('That charger is already a stop.');
      } else {
        _toggleStop(h!);
      }
      return;
    }
    if (_via.length >= _maxStops) {
      _snack('Up to $_maxStops stops. Remove one first.');
      return;
    }
    if (name.isEmpty) {
      _startEdit(_Edit.newStop);
      return;
    }
    final int trip = _routeSeq;
    final PlaceResult? p = await _places.resolve(
      name,
      near: _me ?? _cam.target,
    );
    // The trip was ended or changed while we looked the place up.
    if (!mounted || _dest == null || trip != _routeSeq) return;
    if (p == null) {
      _snack("Couldn't find “$name”. Try another name.");
      return;
    }
    setState(
      () => _via = [..._via, TripPoint(p.name.isEmpty ? name : p.name, p.pos)],
    );
    await _drive();
  }

  // ---------- first-time tips ----------

  late final TourStarter _tourStarter = TourStarter(
    ready: _calm,
    start: _startTour,
  );
  DateTime _tourFrom = DateTime(0);
  bool _touring = false;
  bool _tourMoved = false; // the tips moved the map: go home afterwards

  /// The sample trip of the tips, kept for the next time they show.
  ({TripPoint to, List<RouteResult> routes, DateTime at})? _tourTrip;

  /// The tips come once, after the question about location is answered.
  Future<void> _armTour(LocationIssue issue) async {
    if (await const TourStore().seen(TourSet.driver) || !mounted) return;
    // A message about location is showing: leave time to read it.
    _tourFrom = DateTime.now().add(
      Duration(seconds: issue == LocationIssue.none ? 0 : 4),
    );
    _tourStarter.arm();
  }

  /// The plain map is on screen and nobody is in the middle of something.
  bool _calm() {
    if (!mounted || !widget.active || !_isHome || _touring) return false;
    if (_drawerOpen || _searchFocus.hasFocus) return false;
    if (_listening || _voicePending) return false;
    if (!(ModalRoute.isCurrentOf(context) ?? true)) return false;
    final Duration waited = DateTime.now().difference(_tourFrom);
    // Pins first, but a slow network must not hold the tips back for long.
    return !waited.isNegative &&
        ((_framed && !_stationsLoading) || waited.inSeconds >= 8);
  }

  /// "App tutorial" in Profile.
  void _replayTour() {
    if (!mounted || _dest != null) return;
    if (_searchFocus.hasFocus || _search.text.isNotEmpty) _closeSearch();
    if (_pickedStation != null || _selectedId != null) _clearPick();
    if (_drawerOpen) _closeDrawer();
    _startTour(welcome: false);
  }

  Future<void> _startTour({bool welcome = true}) async {
    if (_touring) return;
    _touring = true;
    _tourMoved = false;
    _tourStarter.stop();
    const TourStore().markSeen(TourSet.driver);
    // No charger to show (offline, for example): those two tips are left out.
    final StationHit? h = _tourCharger();
    final TourEnd? end = await showTour(
      context,
      welcome: welcome,
      lastLabel: 'Get Started',
      steps: [
        if (h != null)
          TourStep(
            title: 'Chargers near you',
            body: 'Each pin is a charger. A green dot means a spot is free now.',
            target: () => _pinRect(h),
            prepare: () => _tourToPin(h),
          ),
        TourStep(
          title: 'Search any place',
          body: 'Look for a charger, an area, or the place you are going to.',
          target: () => rectOf(_barKey),
        ),
        TourStep(
          title: 'Plan a trip',
          body:
              'Pick a destination to see the chargers on your way. Add one as '
              'a stop.',
          // The From / To box, or the search bar if there is no sample trip.
          target: () => rectOf(_barKey),
          radius: 30,
          prepare: _tourToTrip,
          leave: _tourEndTrip,
        ),
        if (h != null)
          TourStep(
            title: 'Know before you go',
            body: h.station.isPowerbunk
                ? 'Check the plug, price and free spots. Directions takes you '
                      'there. Request asks the owner.'
                : 'Check the plug, price and free spots. Directions takes you '
                      'there. Powerbunk hosts also have Request.',
            target: () => _calloutShowing ? rectOf(_calloutKey) : null,
            radius: PbRadii.card,
            prepare: () => _tourToCard(h),
            leave: _clearPick,
          ),
        TourStep(
          title: 'Your profile',
          body:
              'Your vehicles and requests. Have a charger? Switch to Host '
              'here to earn.',
          target: () => rectOf(_profileKey),
        ),
      ],
    );
    _touring = false;
    if (!mounted) return;
    if (_pickedStation != null) _clearPick();
    _tourEndTrip();
    if (_tourMoved && _isHome) _goHome();
    if (end == TourEnd.skipped) _snack(kTourSkipped);
    if (end == TourEnd.share) widget.onShare?.call();
  }

  /// Where the sample trip goes: a real charger, far enough away for a drive.
  TripPoint? _tourPlace() {
    final LatLng? c = _me;
    if (c == null || _map == null || !_index.isReady) return null;
    final StationHit? h = _index
        .nearest(c.latitude, c.longitude, limit: 1000000)
        .where((h) => h.km >= 12 && h.km <= 60)
        .firstOrNull;
    return h == null
        ? null
        : TripPoint(h.station.name, LatLng(h.station.lat, h.station.lng));
  }

  /// Opens a sample trip for its tip. Without a location, a charger further
  /// away or the internet, the tip points at the search bar instead.
  Future<void> _tourToTrip() async {
    final TripPoint? to = _tourTrip?.to ?? _tourPlace();
    if (to == null) return;
    _tourMoved = true;
    _homeKm = 0;
    setState(() {
      _dest = to;
      _from = const TripPoint.me();
      _via = const [];
      _dropRoutes();
      // Previous, or a replay soon after: don't ask Google again.
      if (_tourTrip case final t?) {
        _options = t.routes;
        _optionsAt = t.at;
      }
      _follow = FollowMode.free;
    });
    _closeDrawer();
    // A slow network: the tip comes, and the route is drawn when it's there.
    await _drive().timeout(const Duration(seconds: 4), onTimeout: () {});
    if (!mounted || _dest != to) return;
    if (_routeFailed) return _tourEndTrip();
    if (_options.isNotEmpty) {
      _tourTrip = (to: to, routes: _options, at: _optionsAt);
    }
    await Future<void>.delayed(const Duration(milliseconds: 500)); // the camera
  }

  void _tourEndTrip() {
    if (_dest != null) _endTrip();
  }

  /// The charger the tips are shown on: a Powerbunk host nearby, because it
  /// has the Request button, else the closest one.
  StationHit? _tourCharger() {
    if (_map == null || !_index.isReady) return null;
    final LatLng c = _me ?? _cam.target;
    final List<StationHit> near = _index
        .nearest(c.latitude, c.longitude, limit: 1000000)
        .where((h) => _f.matchesStation(h.station) && _opOk(h.station))
        .toList();
    return near
            .where((h) => h.station.isPowerbunk && h.km <= 10)
            .firstOrNull ??
        near.firstOrNull;
  }

  /// The pin itself is drawn by Google Maps, so its place is worked out.
  Rect? _pinRect(StationHit h) {
    final RenderObject? map = context.findRenderObject();
    if (map is! RenderBox || !map.hasSize) return null;
    final Offset tip =
        mapScreenOf(
          LatLng(h.station.lat, h.station.lng),
          _cam,
          _mapCentre,
        ) +
        _pinFix;
    return Rect.fromCircle(
      center: map.localToGlobal(tip - const Offset(0, 20)),
      radius: 29,
    );
  }

  /// Makes sure the pin is in the open part of the map, and not inside a
  /// numbered bubble.
  Future<void> _tourToPin(StationHit h) async {
    final LatLng p = LatLng(h.station.lat, h.station.lng);
    // The first tip can come before the pins' pictures are ready.
    await _until(() => _iconFor(h) != null, const Duration(seconds: 2));
    if (!mounted) return;
    bool drawn() => _pinHits.any((x) => x.station.id == h.station.id);
    final Rect open = Rect.fromLTRB(
      40,
      _chromeBottom() + 60,
      _mapSize.width - 40,
      _mapSize.height - _closedPx - 40,
    );
    if (!drawn() || !open.contains(mapScreenOf(p, _cam, _mapCentre))) {
      const Duration d = Duration(milliseconds: 650);
      _homeKm = 0;
      _tourMoved = true;
      await _map?.animateCamera(
        CameraUpdate.newLatLngZoom(p, math.max(_cam.zoom, 14.5)),
        duration: d,
      );
      await Future<void>.delayed(d);
      await _until(drawn, const Duration(seconds: 2));
    }
    await _calibrate(h);
  }

  Future<void> _tourToCard(StationHit h) async {
    _tourMoved = true;
    _pickStation(h, log: false); // the host's view count stays honest
    await _until(() => _calloutShowing, const Duration(seconds: 3));
    await Future<void>.delayed(const Duration(milliseconds: 380)); // its pop
  }

  Future<void> _until(bool Function() ok, Duration limit) async {
    const Duration step = Duration(milliseconds: 50);
    for (Duration t = Duration.zero; t < limit; t += step) {
      if (!mounted || ok()) return;
      await Future<void>.delayed(step);
    }
  }

  // ---------- build ----------

  /// Stations to draw as single pins. In a trip: the stops, and the chargers
  /// at the destination and on the way.
  /// Elsewhere: what's in view, minus bubbles. The picked one always shows.
  List<StationHit> get _pinHits {
    final List<StationHit> out = [];
    if (_dest != null) {
      for (final TripPoint v in _via) {
        final Station? st = v.stationId == null
            ? null
            : _index.byId(v.stationId!);
        if (st != null) out.add(StationHit(st, 0));
      }
      final Set<String> stops = {for (final h in out) h.station.id};
      final ({List<NearItem> way, List<NearItem> dest}) t = _tripItems();
      out.addAll(
        [...t.dest, ...t.way]
            .map((it) => it.hit!)
            .where((h) => !stops.contains(h.station.id))
            .take(_pinCap),
      );
      final String? destId = _dest!.stationId;
      final Station? ds = destId == null ? null : _index.byId(destId);
      if (ds != null && !out.any((h) => h.station.id == ds.id)) {
        out.add(StationHit(ds, 0));
      }
    } else {
      for (final StationHit h in _stations) {
        if (_inCluster.contains(h.station.id)) continue;
        if (_f.active && !_f.matchesStation(h.station)) continue;
        out.add(h);
        if (out.length >= _pinCap) break;
      }
    }
    final StationHit? p = _pickedStation;
    if (p != null && !out.any((h) => h.station.id == p.station.id)) out.add(p);
    return out;
  }

  Set<Marker> get _markers {
    return buildChargeMarkers(
      chargers: widget.data.chargers.where(_f.matchesCharger).toList(),
      firstName: widget.data.firstName,
      onChargerTap: (c) => setState(() {
        _selectedId = c.id;
        _pickedStation = null;
      }),
      onChargerInfoTap: widget.onEdit,
      stationIcon: _stationIcon,
      pinHits: _pinHits,
      iconFor: _iconFor,
      selectedStationId: _pickedStation?.station.id,
      onStationTap: _pickStation,
      clusters: _dest != null ? const [] : _clusters,
      clusterIcons: _clusterIcons,
      onClusterTap: (c) {
        _homeKm = 0;
        _map?.animateCamera(
          CameraUpdate.newLatLngZoom(
            c.pos,
            math.max(_cam.zoom + 2, _clusterBelowZoom + 0.5),
          ),
        );
      },
      placeStops: [
        if (_dest != null)
          for (final (int i, TripPoint v) in _via.indexed)
            if (v.stationId == null && v.pos != null)
              if (_pins['stop${i + 1}'] case final BitmapDescriptor icon)
                (v.pos!, icon),
      ],
      picked: _dest == null || _dest!.isMe || _dest!.stationId != null
          ? null
          : PickedPlace(title: _dest!.label, subtitle: '', pos: _dest!.pos!),
      me: _me,
      meIcon: _heading != null ? _beamIcon : _dotIcon,
      heading: _heading,
    );
  }

  @override
  Widget build(BuildContext context) {
    final double top = MediaQuery.of(context).padding.top;
    if (_pinsDark != PbPalette.isDark) {
      // The theme changed: draw the pins and bubbles in its colours.
      _pinsDark = PbPalette.isDark;
      _clusterIcons.clear();
      _loadPins();
      _rebuildClusters();
    }

    // Back steps out one level: search → drawer → charger → trip → app.
    return PopScope(
      canPop: !(widget.active && _hasLayer),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && widget.active) _stepBack();
      },
      child: LayoutBuilder(
        builder: (context, box) {
          _mapSize = box.biggest;
          // Re-measure the bar after layout; setState only on change.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _measureBar(context);
          });
          return Stack(
            children: [
              Positioned.fill(
                child: Listener(
                  behavior: HitTestBehavior.translucent,
                  onPointerMove: (e) {
                    if (e.delta.distance > 1.5) _dropFollow();
                  },
                  child: GoogleMap(
                    initialCameraPosition: _cam,
                    onMapCreated: (c) {
                      _map = c;
                      _frameIfReady();
                    },
                    onCameraMove: (pos) {
                      _cam = pos;
                      if (_calloutFor != null) _camTick.value++;
                      if ((pos.bearing - _bearing.value).abs() > 0.5) {
                        _bearing.value = pos.bearing;
                      }
                    },
                    onCameraIdle: _onIdle,
                    markers: _markers,
                    polylines: _routeLines(),
                    mapType: _mapType,
                    style: pbMapStyle,
                    trafficEnabled: _traffic,
                    padding: EdgeInsets.only(
                      top: _padTop,
                      bottom: _closedPx,
                    ),
                    // We draw our own dot with a heading beam (see _markers).
                    myLocationEnabled: false,
                    myLocationButtonEnabled: false,
                    zoomControlsEnabled: false,
                    mapToolbarEnabled: false,
                    compassEnabled: false,
                    rotateGesturesEnabled: !_northLock,
                    tiltGesturesEnabled: false,
                    onTap: (_) {
                      _searchFocus.unfocus();
                      if (_pickedStation != null) {
                        _clearPick();
                      } else if (_selectedId != null) {
                        setState(() => _selectedId = null);
                      }
                    },
                    onLongPress: _dropPin,
                  ),
                ),
              ),

              // The picked charger's card, right above its pin. Always
              // mounted (empty when nothing is picked) so the drawer below
              // keeps its place in the Stack, and with it its size. (M1)
              Positioned.fill(
                child: ListenableBuilder(
                  listenable: _camOrSheet,
                  builder: (context, _) => _calloutFor == null
                      ? const SizedBox.shrink()
                      : _callout(box),
                ),
              ),

              // The drawer: closed at launch, or full screen.
              Positioned.fill(child: _drawer()),

              // Right-hand control stack: layers, compass, locate.
              // It follows the sheet and hides when the sheet is high.
              ListenableBuilder(
                listenable: _camOrSheet,
                builder: (context, _) {
                  final double e = _extent.value;
                  // Step aside when the charger card reaches down to them.
                  final Offset? pin = _calloutShowing ? _pinOnScreen() : null;
                  final bool hide =
                      e > 0.5 ||
                      (pin != null &&
                          pin.dy - kSelectedPinHeight >
                              box.maxHeight * (1 - e) -
                              12 -
                              (_dest != null ? 214 : 158));
                  // On a small phone with large text a trip's panel comes
                  // down to them: only as many as fit, the most useful ones.
                  final double room =
                      box.maxHeight - _closedPx - 24 - _chromeBottom();
                  final bool showMic =
                      _dest != null && _editing == _Edit.none;
                  final int fits = (room + 10) ~/ 56 - (showMic ? 1 : 0);
                  return Positioned(
                    right: 16,
                    bottom: box.maxHeight * e + 12,
                    child: IgnorePointer(
                      ignoring: hide,
                      child: AnimatedOpacity(
                        duration: PbMotion.quick,
                        opacity: hide ? 0 : 1,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // A trip replaces the search bar and its mic.
                            if (showMic) ...[
                              MapControlButton(
                                icon: LucideIcons.mic300,
                                label: _listening
                                    ? 'Stop listening'
                                    : 'Voice commands',
                                active: _listening,
                                onTap: _toggleVoice,
                              ),
                              const SizedBox(height: 10),
                            ],
                            if (fits >= 2) ...[
                              MapControlButton(
                                icon: LucideIcons.layers300,
                                label: 'Map layers',
                                active:
                                    _mapType != MapType.normal || _traffic,
                                onTap: _openLayers,
                              ),
                              const SizedBox(height: 10),
                            ],
                            if (fits >= 3) ...[
                            ValueListenableBuilder<double>(
                              valueListenable: _bearing,
                              builder: (context, b, _) => MapControlButton(
                                label: _northLock
                                    ? 'Unlock north'
                                    : 'Lock map to north',
                                onTap: _toggleNorthLock,
                                child: CompassIcon(
                                  bearing: b,
                                  locked: _northLock,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            ],
                            MapControlButton(
                              icon: _follow == FollowMode.heading
                                  ? LucideIcons.navigation300
                                  : _follow == FollowMode.centered
                                  ? LucideIcons.locateFixed300
                                  : LucideIcons.locate300,
                              label: 'Use current location',
                              active: _follow != FollowMode.free,
                              onTap: _onLocate,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),

              // Soft scrim behind the status bar so its icons stay readable
              // over busy map tiles. (M3)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: top + 28,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          PbColors.cream.withValues(alpha: 0.85),
                          PbColors.cream.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Floating search bar + drop-down.
              Positioned(
                top: top + 12,
                left: 16,
                right: 16,
                child: Column(
                  children: [
                    Column(
                      key: _chromeKey,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_editing != _Edit.none)
                          _editBar()
                        else if (_dest != null)
                          TripPanel(
                            key: _barKey,
                            from: _from.label,
                            to: _dest!.label,
                            stops: [
                              for (int i = 0; i < _via.length; i++)
                                (name: _via[i].label, time: _stopTime(i)),
                            ],
                            onBack: _exitTrip,
                            onEditFrom: () => _startEdit(_Edit.from),
                            onEditTo: () => _startEdit(_Edit.to),
                            onEditStop: (i) => _startEdit(_Edit.stop, i),
                            onRemoveStop: (i) {
                              setState(() => _via = [..._via]..removeAt(i));
                              _drive();
                            },
                            onSwap: _swap,
                            onMove: _movePoint,
                            onAddStop: _via.length >= _maxStops
                                ? null
                                : () => _startEdit(_Edit.newStop),
                          )
                        else
                          ChargeSearchBar(
                            key: _barKey,
                            controller: _search,
                            focusNode: _searchFocus,
                            data: widget.data,
                            listening: _listening,
                            onChanged: _onQuery,
                            onSubmitted: _smartSearch,
                            onVoice: _toggleVoice,
                            onClear: () {
                              _search.clear();
                              _onQuery('');
                            },
                            // Hook: later this opens the Support screen.
                            onLogoTap: () => SupportLauncher.open?.call(),
                            onBell: widget.onBell,
                            onProfile: widget.onProfile,
                            profileKey: _profileKey,
                          ),
                        if (!_searchFocus.hasFocus &&
                            !_listening &&
                            _editing == _Edit.none) ...[
                          const SizedBox(height: 10),
                          // Stays on top of the open list, so it can be
                          // filtered there too. The details hide it.
                          ValueListenableBuilder<double>(
                            valueListenable: _extent,
                            builder: (context, e, child) => IgnorePointer(
                              ignoring: _detailOpen && e > 0.4,
                              child: AnimatedOpacity(
                                opacity: _detailOpen && e > 0.4 ? 0 : 1,
                                duration: const Duration(milliseconds: 150),
                                child: child,
                              ),
                            ),
                            child: ChargeFilterRow(
                              key: _filterKey,
                              filters: _filters,
                              onOpenAll: _openFilters,
                              tag: _operatorOnly,
                              onClearTag: () {
                                setState(() => _operatorOnly = null);
                                _rebuildClusters();
                              },
                              vehicles: _vehicles,
                              onPickVehicle: _pickVehicle,
                              onAddVehicle: () => openAddVehicle(context),
                              onManageVehicles: () =>
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => const VehiclesScreen(),
                                    ),
                                  ),
                              onChanged: _setFilters,
                            ),
                          ),
                          if (_openRequest != null) ...[
                            const SizedBox(height: 8),
                            ValueListenableBuilder<double>(
                              valueListenable: _extent,
                              builder: (context, e, child) => IgnorePointer(
                                ignoring: e > 0.4,
                                child: AnimatedOpacity(
                                  opacity: e > 0.4 ? 0 : 1,
                                  duration: const Duration(milliseconds: 150),
                                  child: child,
                                ),
                              ),
                              child: ChargeRequestBanner(
                                request: _openRequest!,
                                onTap: () => openRequestStatus(
                                  context,
                                  _openRequest!.id,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
                    if (_listening)
                      VoiceCard(
                        heard: _search.text.trim(),
                        examples: _pickedStation != null
                            ? kVoicePicked
                            : _dest != null
                            ? kVoiceTrip
                            : kVoiceHome,
                        onExample: _say,
                        onStop: _toggleVoice,
                      )
                    else
                      _dropdown(),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  bool get _hasLayer =>
      _searchFocus.hasFocus ||
      _editing != _Edit.none ||
      _drawerOpen ||
      _pickedStation != null ||
      _dest != null;

  void _stepBack() {
    if (_editing != _Edit.none) {
      _cancelEdit();
    } else if (_searchFocus.hasFocus) {
      _closeSearch();
    } else if (_detailOpen || _drawerOpen) {
      // Full-screen drawer: back to the map.
      _closeDetails();
    } else if (_pickedStation != null) {
      _clearPick();
      if (_dest == null) _goHome();
    } else if (_dest != null) {
      _exitTrip();
    }
  }

  /// The search bar while a From / To / stop field is being changed.
  Widget _editBar() {
    final String hint = switch (_editing) {
      _Edit.from => 'Choose start',
      _Edit.to => 'Choose destination',
      _ => 'Add a stop: charger or place',
    };
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: PbColors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [
          BoxShadow(
            color: Color(0x2614101F),
            blurRadius: 20,
            offset: Offset(0, 8),
            spreadRadius: -4,
          ),
        ],
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            onPressed: _cancelEdit,
            icon: Icon(
              LucideIcons.arrowLeft300,
              size: 20,
              color: PbColors.ink,
            ),
          ),
          Expanded(
            child: TextField(
              controller: _search,
              focusNode: _searchFocus,
              autofocus: true,
              onChanged: _onQuery,
              onSubmitted: _smartSearch,
              textInputAction: TextInputAction.search,
              style: TextStyle(
                fontFamily: PbText.family,
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: PbColors.ink,
              ),
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: hint,
                hintStyle: TextStyle(
                  fontFamily: PbText.family,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: PbColors.muted,
                ),
              ),
            ),
          ),
          if (_search.text.isNotEmpty)
            IconButton(
              tooltip: 'Clear',
              onPressed: () {
                _search.clear();
                _onQuery('');
              },
              icon: Icon(LucideIcons.x300, size: 18, color: PbColors.muted),
            ),
        ],
      ),
    );
  }

  /// Works out what the drop-down should list, then lets the widget draw it.
  Widget _dropdown() {
    final String q = _search.text.trim();
    final bool editing = _editing != _Edit.none;
    final SearchIntent? it = q.isEmpty ? null : parseSearch(q);
    final ({List<SearchHit> near, List<SearchHit> far}) st = q.isEmpty
        ? (near: const <SearchHit>[], far: const <SearchHit>[])
        : _stationHits(q);
    // Places, then chargers near first; chargers 25+ km away go below the
    // places. (S2)
    final List<SearchHit> hits = q.isEmpty
        ? const []
        : [
            if (!editing) ..._ownHits(q),
            ...st.near,
            for (final PlaceSuggestion p in _matches)
              SearchHit(title: p.primary, subtitle: p.secondary, place: p),
            ...st.far,
          ];
    SmartRow? smart;
    if (it != null &&
        !editing &&
        // "Chargers near Ad" only once the place has 3+ letters. (S4)
        (it.place.isEmpty
            ? (it.aboutChargers || it.route)
            : it.place.length >= 3)) {
      final String base = it.route
          ? 'Route with the chargers on the way'
          : it.place.isEmpty
          ? 'Around you'
          : 'Map and list of chargers there';
      smart = SmartRow(
        it.label,
        _filters.active && !it.hasFilters
            ? '$base · ${_filters.summary}'
            : base,
        route: it.route,
      );
    }
    return ChargeSearchDropdown(
      active: _searchFocus.hasFocus,
      query: q,
      recents: editing ? const [] : _recents,
      hits: hits,
      searching: _searching,
      onClearRecents: () async {
        await _history.clear();
        if (mounted) setState(() => _recents = const []);
      },
      onRemoveRecent: (r) async {
        final List<String> next = await _history.remove(r);
        if (mounted) setState(() => _recents = next);
      },
      onUseRecent: _useRecent,
      onPickHit: _pickHit,
      saved: _saved.values.toList()
        ..sort(
          (a, b) => (b.savedAt ?? DateTime.now()).compareTo(
            a.savedAt ?? DateTime.now(),
          ),
        ),
      onPickSaved: (s) {
        if (editing) {
          _applyEdit(
            TripPoint(s.name, LatLng(s.lat, s.lng), stationId: s.stationId),
          );
          return;
        }
        _closeSearch();
        _openSaved(s);
      },
      smart: smart,
      onSmart: () => _smartSearch(q),
      onMyLocation: _editing == _Edit.from || _editing == _Edit.to
          ? () => _applyEdit(const TripPoint.me())
          : null,
      // Filter while you search; they apply to what the search shows.
      header: editing
          ? null
          : ChargeQuickFilters(
              filters: _filters,
              onChanged: _setFilters,
              onOpenAll: _openFilters,
            ),
    );
  }

  // ---------- sheet ----------

  Widget _drawer() {
    final bool trip = _dest != null;
    final ({List<NearItem> way, List<NearItem> dest})? t = trip
        ? _tripItems()
        : null;
    // A very long list only gets its first rows.
    final List<NearItem> way = t?.way.take(_pinCap).toList() ?? const [];
    final ({List<NearItem> items, double? closestKm}) near = t != null
        ? (items: [...way, ...t.dest], closestKm: null)
        : _nearItems();
    final List<NearItem> items = near.items;
    final String count = near.closestKm != null
        ? 'Closest is ${fmtKm(near.closestKm!)} away'
        : ChargeSheet.countLabel(items, _stations.length, _listLimit);
    final bool loading =
        _origin == null || (_stationsLoading && items.isEmpty);
    final bool picked = !trip && _pickedStation != null;
    return ChargeDrawer(
      controller: _sheetCtl,
      extent: _extent,
      extra: _drawerExtra,
      openLabel: _pickedStation != null
          ? 'Show the charger details'
          : 'Show the charger list',
      barBottom: _barBottom,
      onExtent: _onDrawerMoved,
      // The details have their own buttons at the bottom.
      showMapButton: !_detailOpen,
      preview: _choosing
          ? null // the route cards are part of the bar
          : trip || picked || _cardsPx == 0
          ? const SizedBox.shrink()
          : ChargeNearPreview(
              loading: loading,
              cards: [
                for (final NearItem it in items.take(2))
                  ChargeNearCard(
                    item: it,
                    firstName: widget.data.firstName,
                    selectedId: _selectedId,
                    onFocusCharger: _focusCharger,
                    onOpenCharger: widget.onEdit,
                    onPickStation: _pickStation,
                  ),
              ],
              emptyText: _stationsError
                  ? 'Check your connection and try again.'
                  : _f.active || _operatorOnly != null
                  ? 'No chargers match. Change the filters or vehicle.'
                  : 'No chargers to show',
            ),
      peek: ChargeSheetPeek(
        title: picked ? 'Charger details' : 'Chargers nearby',
        action: picked ? 'Open' : 'See all',
        subtitle: picked
            ? 'Swipe up to see everything'
            : loading
            ? 'Finding chargers…'
            : (_stationsError && items.isEmpty
                  ? "Couldn't load. Open to try again."
                  : count),
        eta: trip ? _eta : null,
        onStart: trip ? _startNavigation : null,
        routes: _choosing
            ? RouteCards(
                routes: _options,
                chargers: [
                  for (final RouteResult r in _options) _wayOn(r).length,
                ],
                picked: _picked,
                onPick: _pickRoute,
              )
            : null,
      ),
      builder: (sc) {
        _sheetScroll = sc;
        return _sheet(sc, items, count, way.length);
      },
    );
  }

  Widget _sheet(
    ScrollController sc,
    List<NearItem> items,
    String count,
    int wayCount,
  ) {
    final bool trip = _dest != null;
    final StationHit? picked = _pickedStation;
    return ChargeSheet(
      scrollController: sc,
      data: widget.data,
      items: items,
      showSaved: _showSaved,
      savedCount: _saved.length,
      savedRows: _showSaved ? _savedRows() : const [],
      hasOrigin: _origin != null,
      stationsLoading: _stationsLoading,
      stationsError: _stationsError,
      count: count,
      originIsMe: _originIsMe,
      selectedId: _selectedId,
      onModeChanged: (v) => setState(() => _showSaved = v),
      onRetry: () => _loadStations(_origin ?? _fallback, isMe: _originIsMe),
      onFocusCharger: _focusCharger,
      onOpenCharger: widget.onEdit,
      onPickStation: _pickStation,
      onAdd: widget.onAdd,
      filtered: _f.active || _operatorOnly != null,
      sortLine: _f.sort == ChargeSort.nearest
          ? 'Nearest first'
          : 'Sorted by ${_f.sort.label.toLowerCase()}',
      stopIds: {
        for (final TripPoint v in _via)
          if (v.stationId != null) v.stationId!,
      },
      onToggleStop: trip ? _toggleStop : null,
      detail: picked == null
          ? null
          : StationCard(
              embedded: true,
              station: picked.station,
              // Google bills for photos, so not before the drawer opens.
              photos: _photosFor != picked.station.id
                  ? const StationPhotosWaiting()
                  : StationPhotos(
                      key: ValueKey('photos_${picked.station.id}'),
                      station: picked.station,
                      service: context.read<StationPhotoService>(),
                    ),
              distance:
                  _distanceTo(LatLng(picked.station.lat, picked.station.lng)) ??
                  fmtKm(picked.km),
              saved: _saved.containsKey(picked.station.id),
              savedText: _saved[picked.station.id]?.chipText ?? '',
              onClose: _closeDetails,
              onDirections: () => _directionsTo(picked.station),
              onSave: () => _saveStation(picked.station),
              onShare: () => _shareStation(picked.station),
              onReport: () => _reportStation(picked.station),
              onStreetView: () => _openStreetView(
                picked.station.name,
                LatLng(picked.station.lat, picked.station.lng),
              ),
              onRequest: picked.station.isPowerbunk
                  ? () => openRequestCharge(context, picked.station)
                  : null,
              onAddStop:
                  trip &&
                      !_via.any((v) => v.stationId == picked.station.id) &&
                      _via.length < _maxStops
                  ? () => _toggleStop(picked)
                  : null,
            ),
      wayCount: wayCount,
      wayNote: _route != null
          ? null
          : (_routeFailed ? 'No route found' : _eta.title),
    );
  }
}

/// Which trip field the search bar is filling in.
enum _Edit { none, from, to, stop, newStop }
