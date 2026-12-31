import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:powerbunkhost/widgets/pb_fade_on_change.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/models/app_notification.dart';
import 'package:powerbunkhost/models/app_user.dart';
import 'package:powerbunkhost/models/charge_request.dart';
import 'package:powerbunkhost/services/public_charger_repository.dart';
import 'package:powerbunkhost/services/request_repository.dart';
import 'package:powerbunkhost/widgets/block_person.dart';
import 'package:powerbunkhost/widgets/host_requests.dart';
import 'package:powerbunkhost/widgets/manage_charger_sheet.dart';
import 'package:powerbunkhost/widgets/change_charger_sheet.dart';
import 'package:powerbunkhost/models/charger.dart';
import 'package:powerbunkhost/p2/phase1_bridge.dart';
import 'dart:async';
import 'package:powerbunkhost/p2/phase2_host.dart';
import 'package:powerbunkhost/p2/features/phase2/data/firestore_registration_repository.dart';
import 'package:powerbunkhost/models/home_data.dart';
import 'package:powerbunkhost/screens/charge_tab.dart';
import 'package:powerbunkhost/screens/host_tab.dart';
import 'package:powerbunkhost/screens/profile_screen.dart';
import 'package:powerbunkhost/screens/support_tab.dart';
import 'package:powerbunkhost/services/charger_repository.dart';
import 'package:powerbunkhost/services/user_repository.dart';
import 'package:powerbunkhost/state/onboarding_state.dart';
import 'package:powerbunkhost/widgets/charger_edit_sheet.dart';
import 'package:powerbunkhost/widgets/notifications_sheet.dart';
import 'package:powerbunkhost/screens/phone_login_page.dart';
import 'package:provider/provider.dart';
import 'package:powerbunkhost/services/support_launcher.dart';
import 'package:powerbunkhost/core/theme_controller.dart';
import 'package:powerbunkhost/features/voice/voice_command.dart';
import 'package:powerbunkhost/screens/green_impact_screen.dart';

/// The host's home after onboarding: Host / Charge / Support tabs.
/// Owns the live Firestore streams and passes the data down to the tabs.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late final String _uid;
  late final ChargerRepository _repo;
  late final UserRepository _users;
  late final Stream<List<Charger>> _chargers;
  late final Stream<AppUser?> _user;
  late final Stream<List<AppNotification>> _notifs;

  /// Host tab "show on map" sends a charger id here; the Charge tab listens.
  final ValueNotifier<String?> _focus = ValueNotifier<String?>(null);

  List<AppNotification> _latestNotifs = const [];
  List<Charger> _lastChargers = const [];
  String _lastFirst = '';
  StreamSubscription<List<Charger>>? _stageSub;
  final Set<String> _announcing = {};
  String _lastPhone = '';

  // Charging requests to this host, and the public map entries.
  late final RequestRepository _requestRepo;
  late final PublicChargerRepository _publicRepo;
  StreamSubscription<List<ChargeRequest>>? _reqSub;
  StreamSubscription<AppUser?>? _userSub;
  StreamSubscription<Set<String>>? _blockSub;
  List<ChargeRequest> _allRequests = const [];
  Set<String> _blocked = const {};

  /// Open requests from blocked drivers are hidden; finished ones stay, they
  /// are the host's earnings.
  List<ChargeRequest> get _requests => [
    for (final ChargeRequest r in _allRequests)
      if (!r.isOpen || !_blocked.contains(r.driverUid)) r,
  ];
  List<Charger> _chargersNow = const [];
  bool _accepting = true;
  String _firstNow = '';
  final Set<String> _popped = {}; // requests already shown in the popup
  bool _dialogOpen = false;

  @override
  void initState() {
    super.initState();
    _uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    _repo = context.read<ChargerRepository>();
    SupportLauncher.open = _openSupport;
    _users = context.read<UserRepository>();
    _requestRepo = context.read<RequestRepository>();
    _publicRepo = context.read<PublicChargerRepository>();
    // Streams are created once here, never inside build().
    if (_uid.isEmpty) {
      _chargers = const Stream<List<Charger>>.empty();
      _user = const Stream<AppUser?>.empty();
      _notifs = const Stream<List<AppNotification>>.empty();
    } else {
      _watchChargers();
      _user = _users.watchUser(_uid);
      _notifs = _users.watchNotifications(_uid);
      _userSub = _users.watchUser(_uid).listen((u) {
        _accepting = u?.accepting ?? true;
        _firstNow = u?.firstName ?? '';
        _syncPublic();
      }, onError: (Object e) => debugPrint('User watch failed: $e'));
      _reqSub = _requestRepo.watchHosting(_uid).listen((list) {
        if (!mounted) return;
        setState(() => _allRequests = list);
        _syncPublic();
        _popupNext();
      }, onError: (Object e) => debugPrint('Request watch failed: $e'));
      _blockSub = _users.watchBlocked(_uid).listen((ids) {
        if (!mounted) return;
        setState(() => _blocked = ids);
        _syncPublic();
      }, onError: (Object e) => debugPrint('Blocked watch failed: $e'));
    }
    // Back from the first half of a change: go straight on with the second.
    final Charger? changed = context
        .read<OnboardingState>()
        .takeChangedCharger();
    if (changed != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openPhase2(changed);
      });
    }
  }

  Set<String> get _busyIds => {
    for (final ChargeRequest r in _requests)
      if (r.status == RequestStatus.accepted && r.isOpen) r.chargerId,
  };

  /// Live chargers go on the public map; the rest come off it.
  void _syncPublic() {
    _publicRepo.sync(
      uid: _uid,
      chargers: _chargersNow,
      firstName: _firstNow,
      accepting: _accepting,
      busyIds: _busyIds,
    );
  }

  /// New request while the app is open: ask right away, one at a time.
  Future<void> _popupNext() async {
    if (_dialogOpen || !mounted) return;
    ChargeRequest? next;
    for (final ChargeRequest r in _requests.reversed) {
      if (r.status == RequestStatus.pending &&
          r.isOpen &&
          !_popped.contains(r.id)) {
        next = r;
        break;
      }
    }
    if (next == null) return;
    _popped.add(next.id);
    _dialogOpen = true;
    final HostAnswer? a = await showNewRequestDialog(context, next);
    _dialogOpen = false;
    if (a != null) await _answer(next, a);
    _popupNext();
  }

  Future<void> _answer(ChargeRequest r, HostAnswer a) async {
    try {
      switch (a) {
        case HostAnswer.accept:
          await _requestRepo.accept(r.id, hostPhone: _lastPhone);
          if (mounted) _toast('Accepted. The driver can now call you.');
        case HostAnswer.decline:
          await _requestRepo.decline(r.id);
        case HostAnswer.done:
          final int? paid = await askAmountPaid(context);
          if (paid == null) return;
          await _requestRepo.done(r.id, amount: paid > 0 ? paid : null);
          if (mounted) _toast('Marked done.');
        case HostAnswer.report:
          await reportPerson(role: 'driver', requestId: r.id);
        case HostAnswer.block:
          final String who = r.driverName.isEmpty ? 'this driver' : r.driverName;
          if (!await confirmBlock(context, who)) return;
          await _users.block(_uid, r.driverUid);
          if (r.isOpen) await _requestRepo.decline(r.id);
          if (mounted) _toast('Blocked. You can undo this in Profile.');
      }
    } catch (e) {
      debugPrint('Answering request failed: $e');
      if (mounted) {
        _toast("Couldn't update the request. Check your connection.");
      }
    }
  }

  Future<bool> _setAccepting(bool on) async {
    try {
      await _users.setAccepting(_uid, on);
      return true;
    } catch (e) {
      debugPrint('Accepting switch failed: $e');
      if (mounted) _toast("Couldn't change that. Check your connection.");
      return false;
    }
  }

  /// Voice commands the map hands over (see ChargeTab.onVoice).
  Future<void> _onVoice(VoiceAction a) async {
    if (!mounted) return;
    switch (a) {
      case VoiceAction.map:
        _toMap();
      case VoiceAction.host:
        context.read<OnboardingState>().setTab(HomeTab.host);
      case VoiceAction.startAccepting || VoiceAction.stopAccepting:
        if (!_chargersNow.any((c) => c.live)) {
          _toast('You have no live charger yet.');
          return;
        }
        final bool on = a == VoiceAction.startAccepting;
        if (await _setAccepting(on) && mounted) {
          _toast(
            on
                ? 'On. Drivers can send you requests.'
                : 'Paused. Drivers can\'t send you requests.',
          );
        }
      case VoiceAction.impact:
        await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const GreenImpactScreen()),
        );
      case VoiceAction.support:
        _openSupport();
      case VoiceAction.darkMode:
        await context.read<ThemeController>().setMode(ThemeMode.dark);
      case VoiceAction.lightMode:
        await context.read<ThemeController>().setMode(ThemeMode.light);
      default:
        break; // the map runs the others itself
    }
  }

  /// Also the way to try again: a stream that failed never comes back.
  void _watchChargers() {
    _stageSub?.cancel();
    _chargers = _repo.watchChargers(_uid);
    _stageSub = _repo.watchChargers(_uid).listen((list) {
      _chargersNow = list;
      _checkStages(list);
      _syncPublic();
    }, onError: (Object e) => debugPrint('Stage watch failed: $e'));
  }

  @override
  void dispose() {
    if (SupportLauncher.open == _openSupport) SupportLauncher.open = null;
    _stageSub?.cancel();
    _reqSub?.cancel();
    _blockSub?.cancel();
    _userSub?.cancel();
    _focus.dispose();
    super.dispose();
  }

  /// Listing a charger needs a verified phone number (asked only now).
  Future<void> _add() async {
    final bool ok = await requirePhone(
      context,
      reason:
          'To host a charger, verify your mobile number. '
          'Drivers and our team use it to reach you.',
    );
    if (ok && mounted) context.read<OnboardingState>().startAddCharger();
  }

  void _toMap() => context.read<OnboardingState>().setTab(HomeTab.charge);
  void _checkStages(List<Charger> list) {
    for (final c in list) {
      final String id = '${c.id}|${c.stage.name}';
      if (!_announcing.add(id)) continue;
      _repo
          .announceStage(_uid, c)
          .catchError((Object e) {
            debugPrint('Announcing stage failed: $e');
          })
          .whenComplete(() => _announcing.remove(id));
    }
  }

  /// The next step of a charger: its details the first time, or a change
  /// once they were sent. Opening the sent details directly would edit what
  /// drivers see while the host is still typing.
  void _openDetails(Charger c) =>
      c.isSubmitted ? _change(c) : _openPhase2(c);

  void _openPhase2(Charger c) => Phase2Host.open(
    Navigator.of(context),
    data: phase1DataFor(c, _lastPhone),
    registration: c.isSubmitted
        ? ChargerChangeRepository(_repo, _uid, c.id)
        : _repo.registrationFor(_uid, c.id),
    photos: _repo.photosFor(c.id),
  );

  /// Changing a charger always runs both halves again: property, type and
  /// location first, then Phase 2 (see [takeChangedCharger] in initState).
  Future<void> _change(Charger c) async {
    if (!c.canChange) {
      _toast(c.statusHint);
      return;
    }
    final ChangeChoice? choice = await showChangeChargerSheet(context, c);
    if (!mounted) return;
    switch (choice) {
      case ChangeChoice.start:
        context.read<OnboardingState>().startEditCharger(c);
      case ChangeChoice.discard:
        try {
          await _repo.discardChange(_uid, c.id);
          if (mounted) _toast('Your changes were thrown away.');
        } catch (e) {
          debugPrint('Discarding a change failed: $e');
          if (mounted) _toast("Couldn't do that. Check your connection.");
        }
      case null:
        break;
    }
  }

  /// Support is a normal page now, not a tab. Opened from Profile and from
  /// the PB logo on Charge.
  void _openSupport() {
    if (!mounted) return;
    final HomeData data = HomeData(
      chargers: _lastChargers,
      loading: false,
      hasError: false,
      firstName: _lastFirst,
      profileIncomplete: false,
      notifCount: _latestNotifs.length,
    );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          backgroundColor: PbColors.sheet,
          appBar: AppBar(
            backgroundColor: PbColors.sheet,
            elevation: 0,
            scrolledUnderElevation: 0,
            leading: IconButton(
              icon: Icon(Icons.arrow_back, color: PbColors.ink),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          body: SupportTab(data: data, onProfile: _openProfile),
        ),
      ),
    );
  }

  void _openProfile() => openProfile(context);

  void _showOnMap(Charger c) {
    context.read<OnboardingState>().setTab(HomeTab.charge);
    _focus.value = null; // so the same charger can be chosen twice in a row
    _focus.value = c.id;
  }

  void _openNotifications() {
    if (_uid.isEmpty) return;
    showNotificationsSheet(
      context,
      stream: _users.watchNotifications(_uid),
      initial: _latestNotifs,
      onDismiss: (id) {
        _users.deleteNotification(_uid, id).catchError((Object e) {
          debugPrint('Deleting notification failed: $e');
        });
      },
      onTap: _onNotificationTap,
    );
  }

  void _onNotificationTap(AppNotification n) {
    if (!mounted) return;
    if (n.type == NotifType.completeProfile) {
      _openProfile();
      return;
    }
    Charger? c;
    for (final x in _lastChargers) {
      if (x.id == n.chargerId) c = x;
    }
    if (c == null) return;
    switch (n.type) {
      case NotifType.chargerApproved:
        _openDetails(c);
      case NotifType.chargerLive:
        _showOnMap(c);
      default:
        _edit(c);
    }
  }

  Future<void> _edit(Charger c) async {
    final String first = _lastFirst;
    // What the automatic name would be (used as the field's hint).
    final String auto = Charger(
      id: c.id,
      kind: c.kind,
      property: c.property,
      lat: c.lat,
      lng: c.lng,
      addressTitle: c.addressTitle,
      addressSubtitle: c.addressSubtitle,
      locality: c.locality,
      seq: c.seq,
    ).displayName(first);

    final String? result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(PbRadii.sheetTop),
        ),
      ),
      builder: (_) => ChargerEditSheet(
        charger: c,
        initial: c.customName ?? '',
        hint: auto,
        onSave: (text) => _repo.setCustomName(_uid, c.id, text),
        onDelete: () async {
          await _repo.deleteCharger(_uid, c.id);
          await _publicRepo.remove(c.id);
        },
      ),
    );
    if (!mounted) return;
    if (result == 'edit') {
      _change(c);
    } else if (result == 'manage') {
      _manage(c);
    } else if (result == 'deleted') {
      _toast('Charger deleted.');
    }
  }

  Future<void> _manage(Charger c) async {
    final String? r = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(PbRadii.sheetTop),
        ),
      ),
      builder: (_) => ManageChargerSheet(
        charger: c,
        name: c.displayName(_lastFirst),
        repo: _repo,
        uid: _uid,
      ),
    );
    if (mounted && r == 'details') _change(c);
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: PbColors.brand,
          margin: const EdgeInsets.all(24),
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
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final HomeTab tab = context.select<OnboardingState, HomeTab>((s) => s.tab);

    // No bottom bar: the map is home. Host opens from Profile (or as the
    // start screen, if chosen there); Android back on Host returns to the map.
    return PopScope(
      canPop: tab != HomeTab.host,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _toMap();
      },
      child: Scaffold(
        backgroundColor: PbColors.cream,
        body: StreamBuilder<AppUser?>(
          stream: _user,
          builder: (context, userSnap) {
            final AppUser? u = userSnap.data;
            _lastFirst = u?.firstName ?? '';
            _lastPhone = u?.phone ?? '';
            final bool profileIncomplete = u != null && !u.isProfileComplete;

            return StreamBuilder<List<Charger>>(
              stream: _chargers,
              builder: (context, snap) {
                final List<Charger> list = snap.data ?? const [];
                _lastChargers = list;
                final bool loading =
                    !snap.hasData &&
                    snap.connectionState == ConnectionState.waiting;

                return StreamBuilder<List<AppNotification>>(
                  stream: _notifs,
                  builder: (context, nSnap) {
                    _latestNotifs = nSnap.data ?? const [];

                    final HomeData data = HomeData(
                      chargers: list,
                      loading: loading,
                      hasError: snap.hasError,
                      firstName: _lastFirst,
                      profileIncomplete: profileIncomplete,
                      notifCount: _latestNotifs.length,
                      requests: _requests,
                      accepting: _accepting,
                    );

                    return IndexedStack(
                      index: tab.index.clamp(0, 1),
                      children: [
                        // Host tab rises in when opened. (The map tab is a
                        // native view: fading it would make it flicker.)
                        PbFadeOnChange(
                          value: tab == HomeTab.host,
                          child: HostTab(
                          active: tab == HomeTab.host,
                          data: data,
                          onAdd: _add,
                          onEdit: _edit,
                          onDetails: _openDetails,
                          onShowOnMap: _showOnMap,
                          onBell: _openNotifications,
                          onProfile: _openProfile,
                          onMap: _toMap,
                          onRetry: () => setState(_watchChargers),
                          onAnswer: _answer,
                          onAccepting: _setAccepting,
                        ),
                        ),
                        ChargeTab(
                          active: tab == HomeTab.charge,
                          data: data,
                          focus: _focus,
                          onAdd: _add,
                          onEdit: _edit,
                          onBell: _openNotifications,
                          onProfile: _openProfile,
                          onVoice: _onVoice,
                          // For now only: the app still opens on the map.
                          onShare: () => context
                              .read<OnboardingState>()
                              .setTab(HomeTab.host),
                        ),
                      ],
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }
}
