// lib/screens/facility_screen.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:powerbunkhost/p2/features/phase2/data/photo_store.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/state/onboarding_state.dart';
import 'package:powerbunkhost/widgets/option_row.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:powerbunkhost/widgets/pb_screen_layout.dart';
import 'package:powerbunkhost/widgets/pb_tip.dart';
import 'package:powerbunkhost/widgets/selection_card.dart';
import 'package:provider/provider.dart';

class FacilityScreen extends StatefulWidget {
  const FacilityScreen({super.key});

  @override
  State<FacilityScreen> createState() => _FacilityScreenState();
}

class _FacilityScreenState extends State<FacilityScreen> {
  final ScrollController _scroll = ScrollController();
  Timer? _advanceTimer;
  Timer? _scrollTimer;

  @override
  void dispose() {
    _advanceTimer?.cancel();
    _scrollTimer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _onSocket() {
    final s = context.read<OnboardingState>();
    s.selectFacility(FacilityType.socket);
    _scrollTimer?.cancel();
    _advanceTimer?.cancel();
    // Let the user see the selection, then continue automatically.
    _advanceTimer = Timer(const Duration(milliseconds: 520), () {
      if (!mounted) return;
      if (s.facility == FacilityType.socket) s.goTo(OnboardingStep.location);
    });
  }

  void _onEv() {
    final s = context.read<OnboardingState>();
    _advanceTimer?.cancel();
    s.selectFacility(FacilityType.ev);
    // After the list has expanded, scroll so the new rows are visible.
    _scrollTimer?.cancel();
    _scrollTimer = Timer(const Duration(milliseconds: 520), () {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 400),
        curve: PbMotion.curve,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<OnboardingState>();
    final bool evOpen = s.facility == FacilityType.ev;

    return PbScreenLayout(
      step: 2,
      title: 'What will you list?',
      description:
      'Choose the type of charging facility available at your property.',
      onBack: s.back,
      scrollController: _scroll,
      // Home Socket has no sub-choice, so it can continue right away
      // (this matters when coming back to this screen, e.g. to edit).
      ctaVisible: s.charger != null || s.facility == FacilityType.socket,
      cta: PbButton(
        label: 'Continue',
        onPressed: () => s.goTo(OnboardingStep.location),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectionCard(
            imageAsset: 'assets/socket.jpg',
            imageHeight: 128,
            title: 'Home Socket',
            description: 'A suitable power socket for EV charging.',
            selected: s.facility == FacilityType.socket,
            onTap: _onSocket,
          ),
          SelectionCard(
            imageAsset: 'assets/wallbox.jpg',
            imageAlignment: const Alignment(0.2, -0.3),
            imageHeight: 128,
            title: 'EV Charger',
            description: 'A dedicated EV charging unit.',
            selected: evOpen,
            onTap: _onEv,
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 500),
            curve: PbMotion.curve,
            alignment: Alignment.topCenter,
            child: evOpen
                ? _ChargerList(
              selected: s.charger,
              onSelect: s.selectCharger,
              // DC Fast Charger is offered to commercial hosts only.
              showDcFast: s.property == PropertyType.commercial,
            )
                : const SizedBox(width: double.infinity),
          ),
          if (s.kindChanged) ...[
            const SizedBox(height: 16),
            const PbTip(
              "This is a different charger. We'll ask for the price, hours"
              '${kHostPhotos ? ', photos' : ''} and place details again.',
            ),
          ],
        ],
      ),
    );
  }
}

class _ChargerList extends StatelessWidget {
  const _ChargerList({
    required this.selected,
    required this.onSelect,
    required this.showDcFast,
  });

  final ChargerType? selected;
  final ValueChanged<ChargerType> onSelect;
  final bool showDcFast;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 22, bottom: 2),
          child: Text(
            'Which type of charger?',
            style: TextStyle(
              fontFamily: PbText.family,
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: PbColors.indigo,
            ),
          ),
        ),
        OptionRow(
          imageAsset: 'assets/wallbox.jpg',
          imageAlignment: const Alignment(0.2, -0.3),
          title: 'AC Wallbox Charger',
          description: 'A charger fixed to the wall.',
          selected: selected == ChargerType.wallbox,
          onTap: () => onSelect(ChargerType.wallbox),
        ),
        OptionRow(
          imageAsset: 'assets/portable.jpg',
          imageAlignment: const Alignment(-0.1, 0),
          title: 'Portable Charger',
          description: 'A charger you can carry and plug in.',
          selected: selected == ChargerType.portable,
          onTap: () => onSelect(ChargerType.portable),
        ),
        if (showDcFast)
          OptionRow(
            thumb: const DcFastThumb(),
            title: 'DC Fast Charger',
            description: 'A high-power charger for quick charging.',
            selected: selected == ChargerType.dcFast,
            onTap: () => onSelect(ChargerType.dcFast),
          ),
        OptionRow(
          thumb: const UnsureThumb(),
          title: "I'm not sure",
          description: "I'll identify it later.",
          selected: selected == ChargerType.unsure,
          onTap: () => onSelect(ChargerType.unsure),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}