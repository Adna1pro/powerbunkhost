// lib/screens/location_screen.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/services/location_service.dart';
import 'package:powerbunkhost/services/places_service.dart';
import 'package:powerbunkhost/state/onboarding_state.dart';
import 'package:powerbunkhost/widgets/location_card.dart';
import 'package:powerbunkhost/widgets/location_map.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:powerbunkhost/widgets/pb_screen_layout.dart';
import 'package:provider/provider.dart';

class LocationScreen extends StatefulWidget {
  const LocationScreen({super.key});

  @override
  State<LocationScreen> createState() => _LocationScreenState();
}

class _LocationScreenState extends State<LocationScreen>
    with WidgetsBindingObserver {
  final TextEditingController _search = TextEditingController();
  Timer? _debounce;

  // Small phones: used to scroll the address card into view by itself.
  final GlobalKey _cardKey = GlobalKey();
  bool _wasLoading = true;
  bool _revealedOnce = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _wasLoading = context.read<OnboardingState>().cardLoading;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<OnboardingState>().beginDetection();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  /// The user came back from the phone's Settings: try again if we were
  /// waiting for location to be switched on or allowed.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) return;
    final s = context.read<OnboardingState>();
    if (s.needsSearch && !s.cardLoading) s.beginDetection();
  }

  void _onQuery(String v) {
    _debounce?.cancel();
    final s = context.read<OnboardingState>();
    if (v.trim().length < 3) {
      s.clearSearch();
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () => s.search(v));
  }

  /// Scrolls just enough to bring the address card (with "Use this
  /// location") into view. On regular phones it is already visible, so
  /// nothing moves.
  void _revealCard() {
    Future<void>.delayed(const Duration(milliseconds: 150), () {
      final ctx = _cardKey.currentContext;
      if (!mounted || ctx == null || !ctx.mounted) return;
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 450),
        curve: PbMotion.curve,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  /// "Use this location": select it and go straight on (save + next screen),
  /// no second button press needed.
  Future<void> _useAndContinue() async {
    final s = context.read<OnboardingState>();
    if (s.needsSearch) return; // no real location yet: search first
    if (s.cardLoading || s.saving) return; // address still loading
    s.selectLocation();
    await _confirm();
  }

  Future<void> _confirm() async {
    final s = context.read<OnboardingState>();
    final ok = await s.listCharger();
    if (!mounted) return;
    if (ok) {
      // Straight to the host dashboard, no "pending" screen (vision 3.3).
      final bool added = !s.isEditing;
      s.setTab(HomeTab.host);
      s.goTo(OnboardingStep.dashboard);
      if (added) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Charger added. Add its details so drivers can find it.',
            ),
          ),
        );
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Couldn't save your charger. Please try again."),
        ),
      );
    }
  }

  Future<void> _pick(PlaceSuggestion p) async {
    _debounce?.cancel();
    _search.clear();
    FocusScope.of(context).unfocus();
    await context.read<OnboardingState>().pickSuggestion(p);
  }

  /// Message shown in the empty card, by reason.
  String _messageFor(LocationIssue i) {
    switch (i) {
      case LocationIssue.servicesOff:
        return "Your phone's location is switched off. Turn it on, or search "
            'for your address below.';
      case LocationIssue.deniedForever:
        return 'Location permission is blocked. Allow it in Settings, or '
            'search for your address above.';
      case LocationIssue.denied:
        return "You didn't allow location. Allow it to find your charging "
            'space, or search for your address above.';
      case LocationIssue.unavailable:
      case LocationIssue.none:
        return "We couldn't find your position. Try again, or search for "
            'your address above.';
    }
  }

  String _actionLabelFor(LocationIssue i) {
    switch (i) {
      case LocationIssue.servicesOff:
        return 'Turn on location';
      case LocationIssue.deniedForever:
        return 'Open settings';
      case LocationIssue.denied:
        return 'Allow location';
      case LocationIssue.unavailable:
      case LocationIssue.none:
        return 'Try again';
    }
  }

  VoidCallback _actionFor(OnboardingState s) {
    switch (s.locationIssue) {
      case LocationIssue.servicesOff:
        return s.openLocationSettings; // we retry when the user returns
      case LocationIssue.deniedForever:
        return s.openAppSettings; // we retry when the user returns
      case LocationIssue.denied:
      case LocationIssue.unavailable:
      case LocationIssue.none:
        return s.recenter; // asks for permission / looks again
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<OnboardingState>();
    final List<PlaceSuggestion> matches = s.suggestions;

    // The first time the address is found, scroll the card with its
    // "Use this location" button into view (small phones).
    if (_wasLoading &&
        !s.cardLoading &&
        s.locationTitle.isNotEmpty &&
        !_revealedOnce) {
      _revealedOnce = true;
      _revealCard();
    }
    _wasLoading = s.cardLoading;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusScope.of(context).unfocus(),
      child: PbScreenLayout(
        step: 3,
        title: 'Where is your charging space?',
        description:
            'Confirm the location where your charger or socket is available.',
        onBack: s.back,
        cta: PbButton(
          label: 'Confirm location',
          loading: s.saving,
          loadingLabel: 'Saving…',
          onPressed: s.locationSelected ? _confirm : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SearchField(
              controller: _search,
              onChanged: _onQuery,
              hint: s.needsSearch
                  ? 'Search your address...'
                  : 'Search another address...',
            ),
            AnimatedSize(
              duration: PbMotion.card,
              curve: PbMotion.curve,
              alignment: Alignment.topCenter,
              child: matches.isEmpty
                  ? (s.searchError == null
                        ? const SizedBox(width: double.infinity)
                        : Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Text(s.searchError!, style: PbText.message),
                          ))
                  : _Results(matches: matches, onPick: _pick),
            ),
            LocationMap(
              center: s.center,
              moveSeq: s.moveSeq,
              statusLabel: s.mapStatus,
              statusDone: s.mapStatusDone,
              onPinMoved: s.pinMoved,
              onRecenter: s.recenter,
              showMyLocation: s.locationGranted,
              locked: s.needsSearch,
            ),
            KeyedSubtree(
              key: _cardKey,
              child: LocationCard(
                loading: s.cardLoading,
                tag: s.tagLabel,
                title: s.locationTitle,
                subtitle: s.locationSubtitle,
                selected: s.locationSelected,
                onUse: _useAndContinue,
                needsSearch: s.needsSearch,
                message: _messageFor(s.locationIssue),
                actionLabel: _actionLabelFor(s.locationIssue),
                onAction: _actionFor(s),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 54px search field with the same blue focus ring as PbTextField.
class _SearchField extends StatefulWidget {
  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.hint,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String hint;

  @override
  State<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<_SearchField> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return Focus(
      onFocusChange: (f) => setState(() => _focused = f),
      child: AnimatedContainer(
        duration: PbMotion.quick,
        height: 54,
        margin: const EdgeInsets.only(top: 14),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: PbColors.white,
          borderRadius: BorderRadius.circular(PbRadii.field),
          border: Border.all(
            color: _focused ? PbColors.blue : PbColors.line,
            width: 1.5,
          ),
          boxShadow: _focused
              ? const [BoxShadow(color: PbColors.focusRing, spreadRadius: 4)]
              : const [],
        ),
        child: Row(
          children: [
            const Icon(LucideIcons.search, size: 19, color: PbColors.indigo),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: widget.controller,
                onChanged: widget.onChanged,
                textInputAction: TextInputAction.search,
                cursorColor: PbColors.blue,
                style: const TextStyle(
                  fontFamily: PbText.family,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.32,
                  color: PbColors.indigo,
                ),
                decoration: InputDecoration(
                  isCollapsed: true,
                  border: InputBorder.none,
                  hintText: widget.hint,
                  hintStyle: const TextStyle(
                    fontFamily: PbText.family,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.32,
                    color: Color(0x4D171717),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dropdown list of Google Places suggestions.
class _Results extends StatelessWidget {
  const _Results({required this.matches, required this.onPick});

  final List<PlaceSuggestion> matches;
  final ValueChanged<PlaceSuggestion> onPick;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: PbColors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [BoxShadow(color: PbColors.line, spreadRadius: 1)],
      ),
      child: Column(
        children: List.generate(matches.length, (n) {
          final PlaceSuggestion l = matches[n];
          final bool last = n == matches.length - 1;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onPick(l),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                border: last
                    ? null
                    : const Border(bottom: BorderSide(color: PbColors.line)),
              ),
              child: Row(
                children: [
                  const Icon(
                    LucideIcons.mapPin,
                    size: 17,
                    color: PbColors.indigo,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.primary,
                          style: const TextStyle(
                            fontFamily: PbText.family,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: PbColors.indigo,
                          ),
                        ),
                        if (l.secondary.isNotEmpty)
                          Text(
                            l.secondary,
                            style: const TextStyle(
                              fontFamily: PbText.family,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: PbColors.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}
