import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tokens.dart';

/// Light, dark, or "follow the phone". The choice is saved on the device.
///
/// How dark mode works in this app: every colour token (PbColors, Tk, PbText)
/// is a getter that reads [PbPalette.isDark]. This controller flips that flag
/// and tells the app to rebuild, so each screen picks up its new colours the
/// next time it builds. Screens need no theme code of their own.
class ThemeController extends ChangeNotifier with WidgetsBindingObserver {
  ThemeController._(this._prefs, this._mode) {
    WidgetsBinding.instance.addObserver(this);
    _apply(notify: false);
  }

  static const String _key = 'theme_mode';

  /// Reads the saved choice before the first frame, so the app never
  /// flashes the wrong theme on start.
  static Future<ThemeController> load() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final ThemeMode mode = ThemeMode.values.firstWhere(
      (m) => m.name == prefs.getString(_key),
      orElse: () => ThemeMode.system,
    );
    return ThemeController._(prefs, mode);
  }

  final SharedPreferences _prefs;
  ThemeMode _mode;

  ThemeMode get mode => _mode;
  bool get isDark => PbPalette.isDark;

  Future<void> setMode(ThemeMode mode) async {
    if (mode == _mode) return;
    _mode = mode;
    _apply();
    // Notify even when the colours stay the same, so the switch moves.
    notifyListeners();
    await _prefs.setString(_key, mode.name);
  }

  void _apply({bool notify = true}) {
    final bool dark = switch (_mode) {
      ThemeMode.dark => true,
      ThemeMode.light => false,
      ThemeMode.system =>
        WidgetsBinding.instance.platformDispatcher.platformBrightness ==
            Brightness.dark,
    };
    if (dark == PbPalette.isDark) return;
    PbPalette.isDark = dark;
    if (notify) notifyListeners();
  }

  /// The phone switched between light and dark (only matters on "System").
  @override
  void didChangePlatformBrightness() => _apply();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

/// Rebuilds everything below it when the theme changes, and cross-fades
/// from the old colours to the new ones.
///
/// Most widgets read colours straight from the tokens, not from
/// Theme.of(context), so Flutter would not know they need a rebuild. This
/// walks the whole tree once and marks each widget dirty. State (scroll
/// position, open tabs, text typed) is kept, because nothing is recreated.
///
/// The fade: just before the switch we take a picture of the screen, lay it
/// on top, and fade it out over the freshly coloured app underneath.
class PbThemeScope extends StatefulWidget {
  const PbThemeScope({
    super.key,
    required this.controller,
    required this.child,
  });

  final ThemeController controller;
  final Widget child;

  @override
  State<PbThemeScope> createState() => _PbThemeScopeState();
}

class _PbThemeScopeState extends State<PbThemeScope>
    with SingleTickerProviderStateMixin {
  final GlobalKey _boundary = GlobalKey();
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
  );
  bool _wasDark = PbPalette.isDark;
  ui.Image? _snapshot;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChange);
    _fade.addStatusListener((s) {
      if (s == AnimationStatus.dismissed) _dropSnapshot();
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChange);
    _fade.dispose();
    _snapshot?.dispose();
    super.dispose();
  }

  void _dropSnapshot() {
    if (_snapshot == null) return;
    final ui.Image old = _snapshot!;
    setState(() => _snapshot = null);
    old.dispose();
  }

  void _onChange() {
    if (_wasDark == PbPalette.isDark || !mounted) return;
    _wasDark = PbPalette.isDark;

    final bool reduceMotion =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final RenderObject? box = _boundary.currentContext?.findRenderObject();
    if (!reduceMotion && box is RenderRepaintBoundary && !box.debugNeedsPaint) {
      _snapshot?.dispose();
      _snapshot = box.toImageSync(
        pixelRatio: MediaQuery.devicePixelRatioOf(context),
      );
      _fade.value = 1;
      _fade.reverse();
    }

    void mark(Element e) {
      e.markNeedsBuild();
      e.visitChildren(mark);
    }

    (context as Element).visitChildren(mark);
  }

  @override
  Widget build(BuildContext context) {
    final ui.Image? shot = _snapshot;
    return Stack(
      textDirection: TextDirection.ltr,
      fit: StackFit.passthrough,
      children: [
        RepaintBoundary(key: _boundary, child: widget.child),
        if (shot != null)
          Positioned.fill(
            child: IgnorePointer(
              child: FadeTransition(
                opacity: CurvedAnimation(parent: _fade, curve: Curves.easeOut),
                child: RawImage(image: shot, fit: BoxFit.fill),
              ),
            ),
          ),
      ],
    );
  }
}
