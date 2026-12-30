import 'dart:async';

import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/widgets/pb_motion.dart';

/// What the one search bar can do, one line at a time. Short, because the
/// bar also holds the logo, the mic, the bell and the profile.
const List<String> kSearchHints = [
  'Find nearby chargers',
  'Search a destination',
  'Plan your next trip',
  'Chargers on the way',
];

/// The placeholder of the search bar: [kSearchHints], each sliding up in
/// place of the last. Stands still while [controller] has text (the bar
/// hides it then) and starts from the first hint when it is cleared.
class SearchHints extends StatefulWidget {
  const SearchHints({super.key, required this.controller, required this.style});

  final TextEditingController controller;
  final TextStyle style;

  static const Duration every = Duration(seconds: 3);

  /// What a screen reader says, instead of a text that keeps changing.
  static const String label = 'Search chargers, places or plan a trip';

  @override
  State<SearchHints> createState() => _SearchHintsState();
}

class _SearchHintsState extends State<SearchHints> {
  Timer? _timer;
  int _index = 0;
  bool _onScreen = true;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_sync);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Off on the Host side and under other screens.
    _onScreen = TickerMode.valuesOf(context).enabled;
    _sync();
  }

  @override
  void didUpdateWidget(SearchHints old) {
    super.didUpdateWidget(old);
    if (old.controller == widget.controller) return;
    old.controller.removeListener(_sync);
    widget.controller.addListener(_sync);
    _sync();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_sync);
    _timer?.cancel();
    super.dispose();
  }

  void _sync() {
    final bool run = _onScreen && widget.controller.text.isEmpty;
    if (run == (_timer != null)) return;
    _timer?.cancel();
    _timer = null;
    if (!run) return;
    if (_index != 0) setState(() => _index = 0);
    _timer = Timer.periodic(
      SearchHints.every,
      (_) => setState(() => _index = (_index + 1) % kSearchHints.length),
    );
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: SearchHints.label,
    excludeSemantics: true,
    child: ClipRect(
      child: AnimatedSwitcher(
        duration: pbReduceMotion(context)
            ? Duration.zero
            : const Duration(milliseconds: 420),
        switchInCurve: PbMotion.curve,
        switchOutCurve: PbMotion.curve.flipped,
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.centerLeft,
          children: [...previous, ?current],
        ),
        // The new hint comes from below, the old one leaves at the top.
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: Offset(0, child.key == ValueKey<int>(_index) ? 0.7 : -0.7),
              end: Offset.zero,
            ).animate(a),
            child: child,
          ),
        ),
        // Smaller rather than cut off, when the bar is narrow.
        child: FittedBox(
          key: ValueKey<int>(_index),
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            kSearchHints[_index],
            maxLines: 1,
            // Large text would only be shrunk again, and sit too high.
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 1.2),
            style: widget.style,
          ),
        ),
      ),
    ),
  );
}
