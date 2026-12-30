import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The sets of first-time tips. Each one shows by itself only once.
enum TourSet {
  /// The map: a pin, search, a trip, a charger's card, profile.
  driver('tour_driver_seen_v1'),

  /// The Host side before anything is listed.
  hostStart('tour_host_start_seen_v1'),

  /// The Host side once a charger is live.
  hostLive('tour_host_live_seen_v1');

  const TourSet(this.key);

  final String key;
}

/// Remembers on this phone which tips were shown.
class TourStore {
  const TourStore();

  /// When the phone can't tell, the answer is yes: missing the tips once is
  /// better than seeing them every time (they are in Profile too).
  Future<bool> seen(TourSet s) async {
    try {
      return (await SharedPreferences.getInstance()).getBool(s.key) ?? false;
    } catch (e) {
      debugPrint('[tour] $e');
      return true;
    }
  }

  Future<void> markSeen(TourSet s) async {
    try {
      await (await SharedPreferences.getInstance()).setBool(s.key, true);
    } catch (e) {
      debugPrint('[tour] $e');
    }
  }
}

/// "App tutorial" in Profile replays the tips. The map and the Host side
/// register here how to start theirs (like SupportLauncher).
class TourLauncher {
  TourLauncher._();

  static VoidCallback? driver;
  static VoidCallback? host;
}

/// Starts something at the first calm moment: [ready] is asked a few times a
/// second and has to be true twice in a row, so the tips never jump in while
/// a page is still opening.
class TourStarter {
  TourStarter({required this.ready, required this.start});

  final bool Function() ready;
  final VoidCallback start;

  static const Duration every = Duration(milliseconds: 400);
  Timer? _timer;
  int _calm = 0;

  bool get waiting => _timer != null;

  void arm() => _timer ??= Timer.periodic(every, (_) {
    _calm = ready() ? _calm + 1 : 0;
    if (_calm < 2) return;
    stop();
    start();
  });

  void stop() {
    _timer?.cancel();
    _timer = null;
    _calm = 0;
  }
}
